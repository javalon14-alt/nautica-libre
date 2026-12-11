import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'tile_math.dart';
import 'tile_sources.dart';

// PNG transparente de 1x1 para teselas vacías de las capas superpuestas.
final Uint8List _transparentPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

/// Almacén de cartas en el teléfono.
/// Cada tesela se guarda como fichero: tiles/<fuente>/<z>/<x>/<y>.png
/// Si una tesela está en el teléfono se usa sin conexión; si es más antigua
/// que [maxAge] y hay internet, se vuelve a bajar en segundo plano
/// (así las cartas se mantienen actualizadas solas).
class TileCache {
  late Directory _root;
  Duration maxAge = const Duration(days: 30);
  final _client = http.Client();
  final _refreshing = <String>{};

  // Limita las descargas simultáneas para no saturar a los servidores.
  int _active = 0;
  final _queue = <Completer<void>>[];
  static const _maxParallel = 4;

  Future<void> init() async {
    final base = await getApplicationSupportDirectory();
    _root = Directory('${base.path}/tiles');
    await _root.create(recursive: true);
  }

  File _file(TileSource s, int z, int x, int y) =>
      File('${_root.path}/${s.id}/$z/$x/$y.png');

  /// Devuelve los bytes de la tesela: del teléfono si la tiene, si no de internet.
  Future<Uint8List> getTile(TileSource s, int z, int x, int y) async {
    final f = _file(s, z, x, y);
    if (await f.exists()) {
      final age = DateTime.now().difference(await f.lastModified());
      if (age > maxAge) unawaited(_refresh(s, z, x, y));
      return f.readAsBytes();
    }
    if (await File('${f.path}.empty').exists()) return _transparentPng;
    return _download(s, z, x, y);
  }

  /// Se asegura de que la tesela está guardada y al día.
  /// Devuelve true si ha tenido que bajarla.
  Future<bool> ensure(TileSource s, int z, int x, int y) async {
    final f = _file(s, z, x, y);
    for (final candidate in [f, File('${f.path}.empty')]) {
      if (await candidate.exists()) {
        final age = DateTime.now().difference(await candidate.lastModified());
        if (age <= maxAge) return false;
      }
    }
    await _download(s, z, x, y);
    return true;
  }

  Future<void> _refresh(TileSource s, int z, int x, int y) async {
    final key = '${s.id}/$z/$x/$y';
    if (!_refreshing.add(key)) return;
    try {
      await _download(s, z, x, y);
    } catch (_) {
      // Sin conexión: seguimos con la copia guardada.
    } finally {
      _refreshing.remove(key);
    }
  }

  Future<Uint8List> _download(TileSource s, int z, int x, int y) async {
    await _acquire();
    try {
      final r = await _client
          .get(Uri.parse(s.url(z, x, y)), headers: {'User-Agent': userAgent})
          .timeout(const Duration(seconds: 20));
      final f = _file(s, z, x, y);
      if (r.statusCode == 200 && r.bodyBytes.isNotEmpty) {
        await f.parent.create(recursive: true);
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsBytes(r.bodyBytes, flush: true);
        await tmp.rename(f.path);
        return r.bodyBytes;
      }
      if (r.statusCode == 404 && s.overlay) {
        // Tesela vacía (mar sin balizas): lo apuntamos para no pedirla otra vez.
        await f.parent.create(recursive: true);
        await File('${f.path}.empty').writeAsBytes(const []);
        return _transparentPng;
      }
      throw HttpException('HTTP ${r.statusCode} en ${s.id} $z/$x/$y');
    } finally {
      _release();
    }
  }

  Future<void> _acquire() async {
    if (_active < _maxParallel) {
      _active++;
      return;
    }
    final c = Completer<void>();
    _queue.add(c);
    await c.future;
  }

  void _release() {
    if (_queue.isNotEmpty) {
      _queue.removeAt(0).complete();
    } else {
      _active--;
    }
  }

  /// Tamaño ocupado por las cartas, en MB.
  Future<double> sizeMb() async {
    var bytes = 0;
    if (!await _root.exists()) return 0;
    await for (final e in _root.list(recursive: true, followLinks: false)) {
      if (e is File) bytes += await e.length();
    }
    return bytes / (1024 * 1024);
  }

  Future<void> clear() async {
    if (await _root.exists()) await _root.delete(recursive: true);
    await _root.create(recursive: true);
  }
}

/// Proveedor de teselas para flutter_map que usa [TileCache].
class OfflineTileProvider extends TileProvider {
  final TileCache cache;
  final TileSource source;
  OfflineTileProvider(this.cache, this.source);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _CachedTileImage(cache, source, coordinates.z, coordinates.x, coordinates.y);
}

class _CachedTileImage extends ImageProvider<_CachedTileImage> {
  final TileCache cache;
  final TileSource source;
  final int z, x, y;
  const _CachedTileImage(this.cache, this.source, this.z, this.x, this.y);

  @override
  Future<_CachedTileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_CachedTileImage>(this);

  @override
  ImageStreamCompleter loadImage(_CachedTileImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1.0);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final bytes = await cache.getTile(source, z, x, y);
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) =>
      other is _CachedTileImage &&
      other.source.id == source.id &&
      other.z == z &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(source.id, z, x, y);
}

/// Descarga de zonas completas para navegar sin conexión.
class ChartDownloader extends ChangeNotifier {
  final TileCache cache;
  ChartDownloader(this.cache);

  bool running = false;
  bool _cancel = false;
  int total = 0, done = 0, downloaded = 0, failed = 0;
  String label = '';

  // Última posición en la que se hizo la descarga automática.
  double? _autoLat, _autoLon;

  double get progress => total == 0 ? 0 : done / total;

  void cancel() => _cancel = true;

  /// Descarga automática alrededor del barco (~10 millas a la redonda).
  /// Se repite cuando el barco se ha movido más de 3 millas.
  Future<void> autoAround(double lat, double lon, List<TileSource> sources) async {
    if (running) return;
    if (_autoLat != null &&
        (lat - _autoLat!).abs() * 60 < 3 &&
        (lon - _autoLon!).abs() * 60 < 3) {
      return;
    }
    _autoLat = lat;
    _autoLon = lon;
    await downloadArea(
      north: lat + 0.17,
      south: lat - 0.17,
      east: lon + 0.22,
      west: lon - 0.22,
      sources: sources,
      maxZoomCap: 14,
      label: 'Actualizando cartas alrededor del barco',
      maxTiles: 3000,
    );
  }

  /// Descarga todas las teselas de una zona, hasta el zoom máximo de cada fuente.
  Future<void> downloadArea({
    required double north,
    required double south,
    required double east,
    required double west,
    required List<TileSource> sources,
    int minZoom = 6,
    int maxZoomCap = 16,
    String label = 'Descargando cartas',
    int maxTiles = 15000,
  }) async {
    if (running) return;
    final jobs = <(TileSource, TileId)>[];
    for (final s in sources) {
      final maxZ = s.maxOfflineZoom < maxZoomCap ? s.maxOfflineZoom : maxZoomCap;
      final minZ = s.minZoom > minZoom ? s.minZoom : minZoom;
      for (final t in tilesInBounds(
          north: north, south: south, east: east, west: west,
          minZoom: minZ, maxZoom: maxZ)) {
        jobs.add((s, t));
        if (jobs.length >= maxTiles) break;
      }
    }
    running = true;
    _cancel = false;
    total = jobs.length;
    done = downloaded = failed = 0;
    this.label = label;
    notifyListeners();

    var i = 0;
    Future<void> worker() async {
      while (!_cancel && i < jobs.length) {
        final (s, t) = jobs[i++];
        try {
          if (await cache.ensure(s, t.z, t.x, t.y)) downloaded++;
        } catch (_) {
          failed++;
        }
        done++;
        if (done % 20 == 0 || done == total) notifyListeners();
      }
    }

    await Future.wait(List.generate(4, (_) => worker()));
    running = false;
    notifyListeners();
  }

  /// Número de teselas que tendría una zona (para avisar antes de bajarla).
  static int estimate({
    required double north,
    required double south,
    required double east,
    required double west,
    required List<TileSource> sources,
    int minZoom = 6,
  }) {
    var n = 0;
    for (final s in sources) {
      final minZ = s.minZoom > minZoom ? s.minZoom : minZoom;
      n += countTiles(
          north: north, south: south, east: east, west: west,
          minZoom: minZ, maxZoom: s.maxOfflineZoom);
    }
    return n;
  }
}
