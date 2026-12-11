import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../settings.dart';
import 'ais_decoder.dart';
import 'cpa.dart';

/// Un barco visto por AIS.
class AisTarget {
  final int mmsi;
  double? lat, lon, sog, cog;
  int? heading, navStatus, shipType;
  String? name, callsign, destination;
  bool classB = false;
  DateTime lastSeen = DateTime.now();
  CpaResult? cpa;
  bool danger = false;
  String source = '';

  AisTarget(this.mmsi);

  String get label => (name != null && name!.isNotEmpty) ? name! : 'MMSI $mmsi';

  /// Rumbo para dibujar el icono: proa si la hay, si no el rumbo efectivo.
  double get drawAngle => (heading ?? cog ?? 0).toDouble();
}

/// Recibe AIS de varias fuentes, mantiene la lista de blancos y calcula CPA.
class AisManager extends ChangeNotifier {
  final AppSettings settings;
  final Map<int, AisTarget> targets = {};
  final _decoder = AisDecoder();

  Socket? _tcp;
  RawDatagramSocket? _udp;
  Timer? _reconnect, _hubTimer, _cleanup;
  String status = 'AIS desactivado';
  int messages = 0;

  // Posición propia (la pone el GPS) para calcular CPA y la zona de AISHub.
  double? ownLat, ownLon, ownSog, ownCog;

  AisManager(this.settings);

  List<AisTarget> get dangerous => targets.values.where((t) => t.danger).toList();

  Future<void> start() async {
    await stop();
    final parts = <String>[];
    if (settings.aisTcp) {
      _connectTcp();
      parts.add('TCP ${settings.aisHost}:${settings.aisPort}');
    }
    if (settings.aisUdp) {
      _listenUdp();
      parts.add('UDP ${settings.aisUdpPort}');
    }
    if (settings.aisHub && settings.aisHubKey.isNotEmpty) {
      _pollHub();
      _hubTimer = Timer.periodic(const Duration(seconds: 65), (_) => _pollHub());
      parts.add('AISHub');
    }
    status = parts.isEmpty ? 'AIS desactivado' : 'AIS: ${parts.join(' + ')}';
    _cleanup = Timer.periodic(const Duration(seconds: 30), (_) => _purge());
    notifyListeners();
  }

  Future<void> stop() async {
    _reconnect?.cancel();
    _hubTimer?.cancel();
    _cleanup?.cancel();
    await _tcp?.close();
    _tcp?.destroy();
    _tcp = null;
    _udp?.close();
    _udp = null;
  }

  // ---------- Receptor a bordo por TCP ----------
  void _connectTcp() async {
    try {
      final s = await Socket.connect(settings.aisHost, settings.aisPort,
          timeout: const Duration(seconds: 5));
      _tcp = s;
      status = 'AIS conectado (${settings.aisHost}:${settings.aisPort})';
      notifyListeners();
      s
          .cast<List<int>>()
          .transform(const Latin1Decoder(allowInvalid: true))
          .transform(const LineSplitter())
          .listen(
            (line) => _handleLine(line, 'Wi-Fi'),
            onError: (_) => _scheduleReconnect(),
            onDone: _scheduleReconnect,
            cancelOnError: true,
          );
    } catch (_) {
      status = 'Sin conexión con el receptor AIS, reintentando…';
      notifyListeners();
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _tcp = null;
    if (!settings.aisTcp) return;
    _reconnect?.cancel();
    _reconnect = Timer(const Duration(seconds: 5), _connectTcp);
  }

  // ---------- Receptor a bordo por UDP ----------
  void _listenUdp() async {
    try {
      final u = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4, settings.aisUdpPort,
          reuseAddress: true);
      _udp = u;
      u.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = u.receive();
        if (dg == null) return;
        final text = latin1.decode(dg.data, allowInvalid: true);
        for (final line in const LineSplitter().convert(text)) {
          _handleLine(line, 'Wi-Fi');
        }
      });
    } catch (e) {
      status = 'No se pudo abrir el puerto UDP ${settings.aisUdpPort}';
      notifyListeners();
    }
  }

  void _handleLine(String line, String source) {
    final m = _decoder.decodeLine(line);
    if (m == null || m.ownShip) return;
    messages++;
    final t = targets.putIfAbsent(m.mmsi, () => AisTarget(m.mmsi));
    t.source = source;
    t.lastSeen = DateTime.now();
    if (m.isClassB) t.classB = true;
    if (m.hasPosition) {
      t.lat = m.lat;
      t.lon = m.lon;
      t.sog = m.sog ?? t.sog;
      t.cog = m.cog ?? t.cog;
      t.heading = m.heading ?? t.heading;
    }
    t.navStatus = m.navStatus ?? t.navStatus;
    if (m.name != null && m.name!.isNotEmpty) t.name = m.name;
    t.callsign = (m.callsign?.isNotEmpty ?? false) ? m.callsign : t.callsign;
    t.destination = (m.destination?.isNotEmpty ?? false) ? m.destination : t.destination;
    t.shipType = m.shipType ?? t.shipType;
    _updateCpa(t);
    _throttledNotify();
  }

  // ---------- AIS por internet: AISHub ----------
  // Requiere una clave de AISHub (se obtiene gratis compartiendo un receptor).
  Future<void> _pollHub() async {
    final lat = ownLat ?? 39.5, lon = ownLon ?? 2.6; // por defecto, Baleares
    final uri = Uri.parse('https://data.aishub.net/ws.php'
        '?username=${Uri.encodeQueryComponent(settings.aisHubKey)}'
        '&format=1&output=json&compress=0'
        '&latmin=${lat - 0.5}&latmax=${lat + 0.5}'
        '&lonmin=${lon - 0.7}&lonmax=${lon + 0.7}');
    try {
      final r = await http.get(uri).timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (data is! List || data.isEmpty) return;
      final header = data[0] as Map<String, dynamic>;
      if (header['ERROR'] == true) {
        status = 'AISHub: ${header['ERROR_MESSAGE'] ?? 'error'}';
        notifyListeners();
        return;
      }
      if (data.length < 2) return;
      for (final v in (data[1] as List)) {
        final mmsi = (v['MMSI'] as num?)?.toInt();
        if (mmsi == null) continue;
        final t = targets.putIfAbsent(mmsi, () => AisTarget(mmsi));
        t.source = 'Internet';
        t.lat = (v['LATITUDE'] as num?)?.toDouble();
        t.lon = (v['LONGITUDE'] as num?)?.toDouble();
        final sog = (v['SOG'] as num?)?.toDouble();
        t.sog = (sog != null && sog < 102.3) ? sog : t.sog;
        final cog = (v['COG'] as num?)?.toDouble();
        t.cog = (cog != null && cog < 360) ? cog : t.cog;
        final hdg = (v['HEADING'] as num?)?.toInt();
        t.heading = (hdg != null && hdg < 360) ? hdg : t.heading;
        final name = (v['NAME'] as String?)?.trim();
        if (name != null && name.isNotEmpty) t.name = name;
        t.shipType = (v['TYPE'] as num?)?.toInt() ?? t.shipType;
        t.destination = (v['DEST'] as String?)?.trim() ?? t.destination;
        t.lastSeen = DateTime.now();
        _updateCpa(t);
      }
      notifyListeners();
    } catch (_) {
      // Sin internet: lo intentamos en la siguiente vuelta.
    }
  }

  // ---------- CPA y alarmas ----------
  void updateOwnShip(double lat, double lon, double sog, double cog) {
    ownLat = lat;
    ownLon = lon;
    ownSog = sog;
    ownCog = cog;
    for (final t in targets.values) {
      _updateCpa(t);
    }
    _throttledNotify();
  }

  void _updateCpa(AisTarget t) {
    if (ownLat == null || t.lat == null || t.lon == null) return;
    t.cpa = computeCpa(
      ownLat: ownLat!, ownLon: ownLon!, ownSog: ownSog ?? 0, ownCog: ownCog ?? 0,
      tgtLat: t.lat!, tgtLon: t.lon!, tgtSog: t.sog ?? 0, tgtCog: t.cog ?? 0,
    );
    final wasDanger = t.danger;
    t.danger = t.cpa!.cpaNm < settings.cpaAlarmNm &&
        t.cpa!.tcpaMin > 0 &&
        t.cpa!.tcpaMin < settings.tcpaAlarmMin;
    if (t.danger && !wasDanger) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    }
  }

  void _purge() {
    final now = DateTime.now();
    targets.removeWhere((_, t) => now.difference(t.lastSeen).inMinutes > 10);
    notifyListeners();
  }

  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _pendingNotify;
  void _throttledNotify() {
    final now = DateTime.now();
    if (now.difference(_lastNotify).inMilliseconds > 500) {
      _lastNotify = now;
      notifyListeners();
    } else {
      _pendingNotify ??= Timer(const Duration(milliseconds: 500), () {
        _pendingNotify = null;
        _lastNotify = DateTime.now();
        notifyListeners();
      });
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
