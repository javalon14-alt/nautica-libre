import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

// ---------------- Cálculos de navegación ----------------

/// Distancia ortodrómica en millas náuticas.
double distanceNm(LatLng a, LatLng b) {
  const r = 3440.065; // radio terrestre en millas
  final la1 = a.latitude * math.pi / 180, la2 = b.latitude * math.pi / 180;
  final dLa = la2 - la1;
  final dLo = (b.longitude - a.longitude) * math.pi / 180;
  final h = math.pow(math.sin(dLa / 2), 2) +
      math.cos(la1) * math.cos(la2) * math.pow(math.sin(dLo / 2), 2);
  return 2 * r * math.asin(math.sqrt(h.toDouble()));
}

/// Rumbo verdadero inicial de a hacia b, en grados.
double bearingDeg(LatLng a, LatLng b) {
  final la1 = a.latitude * math.pi / 180, la2 = b.latitude * math.pi / 180;
  final dLo = (b.longitude - a.longitude) * math.pi / 180;
  final y = math.sin(dLo) * math.cos(la2);
  final x = math.cos(la1) * math.sin(la2) - math.sin(la1) * math.cos(la2) * math.cos(dLo);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

double pathLengthNm(List<LatLng> pts) {
  var d = 0.0;
  for (var i = 1; i < pts.length; i++) {
    d += distanceNm(pts[i - 1], pts[i]);
  }
  return d;
}

String fmtDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}min' : '${m}min';
}

String fmtDate(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year} '
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

// ---------------- Recorridos ----------------

class TrackPoint {
  final double lat, lon, sog;
  final DateTime t;
  const TrackPoint(this.lat, this.lon, this.t, this.sog);
  LatLng get pos => LatLng(lat, lon);

  List<Object> toJson() => [lat, lon, t.millisecondsSinceEpoch, sog];
  factory TrackPoint.fromJson(List<dynamic> j) => TrackPoint(
        (j[0] as num).toDouble(),
        (j[1] as num).toDouble(),
        DateTime.fromMillisecondsSinceEpoch((j[2] as num).toInt()),
        (j[3] as num).toDouble(),
      );
}

class Track {
  final String id;
  String name;
  final List<TrackPoint> points;
  Track(this.id, this.name, this.points);

  List<LatLng> get latLngs => points.map((p) => p.pos).toList();
  double get lengthNm => pathLengthNm(latLngs);
  Duration get duration => points.length < 2
      ? Duration.zero
      : points.last.t.difference(points.first.t);
  double get avgSog {
    final h = duration.inSeconds / 3600;
    return h > 0 ? lengthNm / h : 0;
  }

  double get maxSog => points.fold(0.0, (m, p) => p.sog > m ? p.sog : m);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'points': points.map((p) => p.toJson()).toList(),
      };
  factory Track.fromJson(Map<String, dynamic> j) => Track(
        j['id'] as String,
        j['name'] as String,
        (j['points'] as List).map((p) => TrackPoint.fromJson(p as List)).toList(),
      );
}

// ---------------- Rutas ----------------

class NavRoute {
  final String id;
  String name;
  final List<LatLng> points;
  NavRoute(this.id, this.name, this.points);

  double get lengthNm => pathLengthNm(points);

  NavRoute copy() => NavRoute(id, name, List.of(points));
  NavRoute reversed() =>
      NavRoute(id, '$name (inversa)', points.reversed.toList());

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'points': points.map((p) => [p.latitude, p.longitude]).toList(),
      };
  factory NavRoute.fromJson(Map<String, dynamic> j) => NavRoute(
        j['id'] as String,
        j['name'] as String,
        (j['points'] as List)
            .map((p) => LatLng(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()))
            .toList(),
      );
}

String newId() => DateTime.now().millisecondsSinceEpoch.toString();

// ---------------- Almacenamiento en el teléfono ----------------

/// Guarda recorridos y rutas como ficheros JSON en el teléfono.
class NavStore extends ChangeNotifier {
  late Directory _tracksDir, _routesDir;
  final List<Track> tracks = [];
  final List<NavRoute> routes = [];

  Future<void> init() async {
    final base = await getApplicationDocumentsDirectory();
    _tracksDir = Directory('${base.path}/recorridos');
    _routesDir = Directory('${base.path}/rutas');
    await _tracksDir.create(recursive: true);
    await _routesDir.create(recursive: true);
    tracks
      ..clear()
      ..addAll(await _loadAll(_tracksDir, (j) => Track.fromJson(j)));
    routes
      ..clear()
      ..addAll(await _loadAll(_routesDir, (j) => NavRoute.fromJson(j)));
    tracks.sort((a, b) => b.id.compareTo(a.id));
    routes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<List<T>> _loadAll<T>(Directory d, T Function(Map<String, dynamic>) parse) async {
    final out = <T>[];
    await for (final f in d.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        out.add(parse(jsonDecode(await f.readAsString()) as Map<String, dynamic>));
      } catch (_) {
        // Fichero dañado: lo ignoramos.
      }
    }
    return out;
  }

  Future<void> _write(Directory d, String id, Map<String, dynamic> json) async {
    final f = File('${d.path}/$id.json');
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(json), flush: true);
    await tmp.rename(f.path);
  }

  Future<void> saveTrack(Track t) async {
    await _write(_tracksDir, t.id, t.toJson());
    if (!tracks.any((x) => x.id == t.id)) tracks.insert(0, t);
    notifyListeners();
  }

  Future<void> deleteTrack(Track t) async {
    tracks.removeWhere((x) => x.id == t.id);
    final f = File('${_tracksDir.path}/${t.id}.json');
    if (await f.exists()) await f.delete();
    notifyListeners();
  }

  Future<void> saveRoute(NavRoute r) async {
    await _write(_routesDir, r.id, r.toJson());
    final i = routes.indexWhere((x) => x.id == r.id);
    if (i >= 0) {
      routes[i] = r;
    } else {
      routes.add(r);
    }
    routes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    notifyListeners();
  }

  Future<void> deleteRoute(NavRoute r) async {
    routes.removeWhere((x) => x.id == r.id);
    final f = File('${_routesDir.path}/${r.id}.json');
    if (await f.exists()) await f.delete();
    notifyListeners();
  }
}
