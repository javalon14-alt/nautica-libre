import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:nautica_libre/nav/nav_data.dart';

void main() {
  test('Un minuto de latitud es una milla', () {
    expect(distanceNm(const LatLng(42, -8.7), const LatLng(42 + 1 / 60, -8.7)),
        closeTo(1.0, 0.01));
  });

  test('Rumbos', () {
    const a = LatLng(42, -8.7);
    expect(bearingDeg(a, const LatLng(42.1, -8.7)), closeTo(0, 0.1));
    expect(bearingDeg(a, const LatLng(42, -8.6)), closeTo(90, 0.1));
    expect(bearingDeg(a, const LatLng(41.9, -8.7)), closeTo(180, 0.1));
    expect(bearingDeg(a, const LatLng(42, -8.8)), closeTo(270, 0.1));
  });

  test('Ruta se guarda y se lee igual', () {
    final r = NavRoute('1', 'Prueba', [const LatLng(42.4, -8.7), const LatLng(42.3, -8.9)]);
    final r2 = NavRoute.fromJson(r.toJson());
    expect(r2.name, 'Prueba');
    expect(r2.points.length, 2);
    expect(r2.lengthNm, closeTo(r.lengthNm, 1e-9));
  });

  test('Recorrido: distancia y velocidad media', () {
    final t0 = DateTime(2026, 1, 1, 10);
    final t = Track('1', 'x', [
      TrackPoint(42, -8.7, t0, 5),
      TrackPoint(42 + 1 / 60, -8.7, t0.add(const Duration(minutes: 12)), 5),
    ]);
    expect(t.lengthNm, closeTo(1.0, 0.01));
    expect(t.avgSog, closeTo(5.0, 0.1));
    final t2 = Track.fromJson(t.toJson());
    expect(t2.points.length, 2);
  });
}
