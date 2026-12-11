// Decodificador AIS (NMEA 0183, sentencias !AIVDM / !AIVDO).
// Soporta los mensajes más útiles para un barco de recreo:
//   1, 2, 3  -> posición clase A
//   5        -> datos estáticos clase A (nombre, tipo, destino...)
//   18       -> posición clase B
//   19       -> posición + datos clase B extendido
//   24       -> datos estáticos clase B (parte A: nombre, parte B: tipo)
//
// Código Dart puro (sin Flutter) para poder probarlo con `flutter test`.

/// Resultado de decodificar un mensaje AIS completo.
class AisMessage {
  final int type;
  final int mmsi;
  double? lat;
  double? lon;
  double? sog; // nudos
  double? cog; // grados
  int? heading; // grados
  int? navStatus;
  String? name;
  String? callsign;
  int? shipType;
  int? imo;
  String? destination;
  double? draught;
  int? dimBow, dimStern, dimPort, dimStarboard;
  int? partNo; // solo mensaje 24
  bool ownShip; // true si venía en !AIVDO (nuestro propio transpondedor)

  AisMessage(this.type, this.mmsi, {this.ownShip = false});

  bool get hasPosition => lat != null && lon != null;
  bool get isClassB => type == 18 || type == 19 || type == 24;
}

class AisDecoder {
  // Fragmentos pendientes de mensajes multiparte.
  final Map<String, List<String?>> _pending = {};
  final Map<String, DateTime> _pendingTime = {};

  /// Procesa una línea NMEA. Devuelve el mensaje si está completo y es válido.
  AisMessage? decodeLine(String raw) {
    final line = raw.trim();
    final start = line.indexOf('!');
    if (start < 0) return null;
    final s = line.substring(start);
    if (!(s.startsWith('!AIVDM') ||
        s.startsWith('!AIVDO') ||
        s.startsWith('!BSVDM') ||
        s.startsWith('!ABVDM'))) {
      return null;
    }
    if (!checksumOk(s)) return null;

    final star = s.indexOf('*');
    final fields = s.substring(1, star).split(',');
    if (fields.length < 7) return null;

    final ownShip = fields[0].endsWith('VDO');
    final total = int.tryParse(fields[1]) ?? 1;
    final partNum = int.tryParse(fields[2]) ?? 1;
    final seqId = fields[3];
    final channel = fields[4];
    final payload = fields[5];

    String fullPayload;
    if (total == 1) {
      fullPayload = payload;
    } else {
      _cleanOld();
      final key = '$seqId-$channel-$total';
      final parts = _pending.putIfAbsent(key, () => List<String?>.filled(total, null));
      _pendingTime[key] = DateTime.now();
      if (partNum < 1 || partNum > total) return null;
      parts[partNum - 1] = payload;
      if (parts.any((p) => p == null)) return null;
      fullPayload = parts.join();
      _pending.remove(key);
      _pendingTime.remove(key);
    }
    return decodePayload(fullPayload, ownShip: ownShip);
  }

  void _cleanOld() {
    final now = DateTime.now();
    final old = _pendingTime.entries
        .where((e) => now.difference(e.value).inSeconds > 10)
        .map((e) => e.key)
        .toList();
    for (final k in old) {
      _pending.remove(k);
      _pendingTime.remove(k);
    }
  }

  /// Comprueba el checksum NMEA (XOR entre '!' y '*').
  static bool checksumOk(String s) {
    final star = s.indexOf('*');
    if (star < 0 || star + 3 > s.length) return false;
    var x = 0;
    for (var i = 1; i < star; i++) {
      x ^= s.codeUnitAt(i);
    }
    final given = int.tryParse(s.substring(star + 1, star + 3), radix: 16);
    return given == x;
  }

  /// Decodifica el payload armado en 6 bits.
  static AisMessage? decodePayload(String payload, {bool ownShip = false}) {
    final bits = _BitReader.fromPayload(payload);
    if (bits.length < 38) return null;
    final type = bits.uint(0, 6);
    final mmsi = bits.uint(8, 30);
    final m = AisMessage(type, mmsi, ownShip: ownShip);

    switch (type) {
      case 1:
      case 2:
      case 3:
        if (bits.length < 137) return null;
        m.navStatus = bits.uint(38, 4);
        m.sog = _sog(bits.uint(50, 10));
        m.lon = _lon(bits.int_(61, 28));
        m.lat = _lat(bits.int_(89, 27));
        m.cog = _cog(bits.uint(116, 12));
        m.heading = _hdg(bits.uint(128, 9));
        break;
      case 18:
        if (bits.length < 133) return null;
        m.sog = _sog(bits.uint(46, 10));
        m.lon = _lon(bits.int_(57, 28));
        m.lat = _lat(bits.int_(85, 27));
        m.cog = _cog(bits.uint(112, 12));
        m.heading = _hdg(bits.uint(124, 9));
        break;
      case 19:
        if (bits.length < 271) return null;
        m.sog = _sog(bits.uint(46, 10));
        m.lon = _lon(bits.int_(57, 28));
        m.lat = _lat(bits.int_(85, 27));
        m.cog = _cog(bits.uint(112, 12));
        m.heading = _hdg(bits.uint(124, 9));
        m.name = bits.text(143, 120);
        m.shipType = bits.uint(263, 8);
        m.dimBow = bits.uint(271, 9);
        m.dimStern = bits.uint(280, 9);
        m.dimPort = bits.uint(289, 6);
        m.dimStarboard = bits.uint(295, 6);
        break;
      case 5:
        if (bits.length < 420) return null;
        m.imo = bits.uint(40, 30);
        m.callsign = bits.text(70, 42);
        m.name = bits.text(112, 120);
        m.shipType = bits.uint(232, 8);
        m.dimBow = bits.uint(240, 9);
        m.dimStern = bits.uint(249, 9);
        m.dimPort = bits.uint(258, 6);
        m.dimStarboard = bits.uint(264, 6);
        m.draught = bits.uint(294, 8) / 10.0;
        m.destination = bits.text(302, 120);
        break;
      case 24:
        if (bits.length < 160) return null;
        m.partNo = bits.uint(38, 2);
        if (m.partNo == 0) {
          m.name = bits.text(40, 120);
        } else if (m.partNo == 1 && bits.length >= 162) {
          m.shipType = bits.uint(40, 8);
          m.callsign = bits.text(90, 42);
          m.dimBow = bits.uint(132, 9);
          m.dimStern = bits.uint(141, 9);
          m.dimPort = bits.uint(150, 6);
          m.dimStarboard = bits.uint(156, 6);
        }
        break;
      default:
        return null; // tipo no soportado
    }
    return m;
  }

  static double? _sog(int v) => v == 1023 ? null : v / 10.0;
  static double? _cog(int v) => v >= 3600 ? null : v / 10.0;
  static int? _hdg(int v) => v == 511 ? null : v;
  static double? _lon(int v) {
    final d = v / 600000.0;
    return (d.abs() > 180) ? null : _round6(d);
  }

  static double? _lat(int v) {
    final d = v / 600000.0;
    return (d.abs() > 90) ? null : _round6(d);
  }

  static double _round6(double d) => (d * 1e6).round() / 1e6;
}

class _BitReader {
  final List<int> _bits; // 0/1
  _BitReader(this._bits);

  factory _BitReader.fromPayload(String payload) {
    final bits = <int>[];
    for (final c in payload.codeUnits) {
      var v = c - 48;
      if (v > 40) v -= 8;
      if (v < 0 || v > 63) continue;
      for (var i = 5; i >= 0; i--) {
        bits.add((v >> i) & 1);
      }
    }
    return _BitReader(bits);
  }

  int get length => _bits.length;

  int uint(int start, int len) {
    var v = 0;
    for (var i = start; i < start + len; i++) {
      v = (v << 1) | (i < _bits.length ? _bits[i] : 0);
    }
    return v;
  }

  // Entero con signo (complemento a dos).
  int int_(int start, int len) {
    final v = uint(start, len);
    if ((v & (1 << (len - 1))) != 0) return v - (1 << len);
    return v;
  }

  String text(int start, int len) {
    final sb = StringBuffer();
    for (var i = start; i + 6 <= start + len && i + 6 <= _bits.length; i += 6) {
      var v = uint(i, 6);
      if (v < 32) v += 64;
      sb.writeCharCode(v);
    }
    return sb.toString().replaceAll('@', ' ').trim();
  }
}

/// Descripción en castellano del tipo de barco AIS.
String shipTypeName(int? t) {
  if (t == null || t == 0) return 'Desconocido';
  if (t == 30) return 'Pesca';
  if (t == 31 || t == 32) return 'Remolcador';
  if (t == 33) return 'Dragado';
  if (t == 34) return 'Buceo';
  if (t == 35) return 'Militar';
  if (t == 36) return 'Velero';
  if (t == 37) return 'Recreo';
  if (t == 50) return 'Práctico';
  if (t == 51) return 'Salvamento (SAR)';
  if (t == 52) return 'Remolcador';
  if (t == 55) return 'Autoridad';
  if (t == 58) return 'Médico';
  if (t >= 40 && t < 50) return 'Alta velocidad';
  if (t >= 60 && t < 70) return 'Pasaje';
  if (t >= 70 && t < 80) return 'Carga';
  if (t >= 80 && t < 90) return 'Petrolero';
  return 'Otro';
}

const navStatusNames = <int, String>{
  0: 'Navegando a motor',
  1: 'Fondeado',
  2: 'Sin gobierno',
  3: 'Maniobra restringida',
  4: 'Restringido por calado',
  5: 'Amarrado',
  6: 'Varado',
  7: 'Pescando',
  8: 'Navegando a vela',
};
