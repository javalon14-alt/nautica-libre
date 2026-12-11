import 'dart:math' as math;

/// Resultado del cálculo de punto de máxima aproximación.
class CpaResult {
  final double cpaNm; // distancia mínima, millas náuticas
  final double tcpaMin; // minutos hasta el CPA (negativo = ya pasó)
  final double rangeNm; // distancia actual
  final double bearing; // demora verdadera al blanco
  const CpaResult(this.cpaNm, this.tcpaMin, this.rangeNm, this.bearing);
}

/// CPA/TCPA con aproximación de plano local (válida a pocas millas).
CpaResult computeCpa({
  required double ownLat,
  required double ownLon,
  required double ownSog,
  required double ownCog,
  required double tgtLat,
  required double tgtLon,
  required double tgtSog,
  required double tgtCog,
}) {
  final latRad = ownLat * math.pi / 180;
  // Posición relativa en millas (x = este, y = norte).
  final dx = (tgtLon - ownLon) * 60 * math.cos(latRad);
  final dy = (tgtLat - ownLat) * 60;
  // Velocidades en nudos.
  double vx(double sog, double cog) => sog * math.sin(cog * math.pi / 180);
  double vy(double sog, double cog) => sog * math.cos(cog * math.pi / 180);
  final rvx = vx(tgtSog, tgtCog) - vx(ownSog, ownCog);
  final rvy = vy(tgtSog, tgtCog) - vy(ownSog, ownCog);

  final range = math.sqrt(dx * dx + dy * dy);
  var bearing = math.atan2(dx, dy) * 180 / math.pi;
  if (bearing < 0) bearing += 360;

  final v2 = rvx * rvx + rvy * rvy;
  if (v2 < 1e-9) {
    return CpaResult(range, double.infinity, range, bearing);
  }
  final tHours = -(dx * rvx + dy * rvy) / v2;
  final cx = dx + rvx * tHours;
  final cy = dy + rvy * tHours;
  return CpaResult(math.sqrt(cx * cx + cy * cy), tHours * 60, range, bearing);
}
