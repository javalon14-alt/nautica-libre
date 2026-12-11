import 'dart:math' as math;

/// Conversión lat/lon <-> número de tesela (proyección Web Mercator).
int lonToTileX(double lon, int z) =>
    ((lon + 180) / 360 * (1 << z)).floor().clamp(0, (1 << z) - 1).toInt();

int latToTileY(double lat, int z) {
  final r = lat.clamp(-85.0511, 85.0511).toDouble() * math.pi / 180;
  final y = (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * (1 << z);
  return y.floor().clamp(0, (1 << z) - 1).toInt();
}

class TileId {
  final int z, x, y;
  const TileId(this.z, this.x, this.y);
}

/// Todas las teselas que cubren un rectángulo entre dos niveles de zoom.
Iterable<TileId> tilesInBounds({
  required double north,
  required double south,
  required double east,
  required double west,
  required int minZoom,
  required int maxZoom,
}) sync* {
  for (var z = minZoom; z <= maxZoom; z++) {
    final x0 = lonToTileX(west, z), x1 = lonToTileX(east, z);
    final y0 = latToTileY(north, z), y1 = latToTileY(south, z);
    for (var x = x0; x <= x1; x++) {
      for (var y = y0; y <= y1; y++) {
        yield TileId(z, x, y);
      }
    }
  }
}

int countTiles({
  required double north,
  required double south,
  required double east,
  required double west,
  required int minZoom,
  required int maxZoom,
}) {
  var n = 0;
  for (var z = minZoom; z <= maxZoom; z++) {
    final dx = lonToTileX(east, z) - lonToTileX(west, z) + 1;
    final dy = latToTileY(south, z) - latToTileY(north, z) + 1;
    n += dx * dy;
  }
  return n;
}
