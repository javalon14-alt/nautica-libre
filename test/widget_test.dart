// Este archivo existe para que `flutter create .` no genere el test de ejemplo
// (que no compila con esta app).
import 'package:flutter_test/flutter_test.dart';
import 'package:nautica_libre/charts/tile_math.dart';

void main() {
  test('Teselas de Palma a zoom 10', () {
    expect(lonToTileX(2.65, 10), 519);
    expect(latToTileY(39.57, 10), 389);
  });
}
