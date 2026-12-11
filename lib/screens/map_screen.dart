import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../ais/ais_decoder.dart';
import '../ais/ais_manager.dart';
import '../charts/offline_tiles.dart';
import '../charts/tile_sources.dart';
import '../main.dart';
import 'ais_list_screen.dart';
import 'settings_screen.dart';

class MapScreen extends StatefulWidget {
  final AppServices s;
  const MapScreen(this.s, {super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  bool _follow = true;
  late final Listenable _all;
  // Un proveedor por fuente, reutilizado entre redibujados para no recargar teselas.
  final _providers = <String, OfflineTileProvider>{};

  AppServices get s => widget.s;

  // Modo normal: mapa IGN (costa nítida). Modo profundidades: colores de
  // EMODnet con la línea de costa oficial del IHM encima.
  List<TileSource> get _activeSources => [
        if (s.settings.showDepthColors) ...[emodnetDepth, ihmCoast] else ignBase,
        if (s.settings.showSeamarks) openSeaMap,
      ];

  @override
  void initState() {
    super.initState();
    _all = Listenable.merge([s.gps, s.ais, s.downloader, s.settings]);
    s.gps.addListener(_onGps);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!s.settings.disclaimerAccepted) await _showDisclaimer();
      await s.gps.start();
      await s.ais.start();
    });
  }

  @override
  void dispose() {
    s.gps.removeListener(_onGps);
    super.dispose();
  }

  void _onGps() {
    final lat = s.gps.lat, lon = s.gps.lon;
    if (lat == null || lon == null) return;
    s.ais.updateOwnShip(lat, lon, s.gps.sogKn, s.gps.cog);
    if (_follow) _map.move(LatLng(lat, lon), _map.camera.zoom);
    if (s.settings.autoDownload) {
      s.downloader.autoAround(lat, lon, _activeSources);
    }
  }

  Future<void> _showDisclaimer() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('Aviso importante'),
        content: const Text(
            'Esta app es una ayuda a la navegación y NO sustituye a las cartas '
            'oficiales ni a los equipos reglamentarios.\n\n'
            'Las cartas que descarga (IGN, IHM, EMODnet y OpenSeaMap) son públicas pero no '
            'están certificadas para navegación. El AIS solo muestra barcos que '
            'emiten AIS.'),
        actions: [
          FilledButton(
            onPressed: () {
              s.settings.disclaimerAccepted = true;
              s.settings.save();
              Navigator.pop(c);
            },
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadVisible() async {
    final b = _map.camera.visibleBounds;
    final n = ChartDownloader.estimate(
        north: b.north, south: b.south, east: b.east, west: b.west,
        sources: _activeSources);
    final mb = (n * 0.015).toStringAsFixed(0); // ~15 KB por tesela
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Descargar esta zona'),
        content: Text(n > 15000
            ? 'La zona es muy grande ($n teselas). Acerca el mapa y vuelve a probar.'
            : 'Se descargarán unas $n teselas (≈ $mb MB) para usarlas sin '
                'conexión. Mejor con Wi-Fi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          if (n <= 15000)
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Descargar')),
        ],
      ),
    );
    if (ok == true) {
      s.downloader.downloadArea(
          north: b.north, south: b.south, east: b.east, west: b.west,
          sources: _activeSources, label: 'Descargando zona');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: _all,
        builder: (context, _) => Stack(
          children: [
            _buildMap(),
            SafeArea(child: _buildTopBar()),
            Positioned(left: 0, right: 0, bottom: 0, child: _buildBottomPanel()),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton.small(
              heroTag: 'settings',
              tooltip: 'Ajustes',
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => SettingsScreen(s))),
              child: const Icon(Icons.settings),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.small(
              heroTag: 'ais',
              tooltip: 'Barcos AIS',
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => AisListScreen(s.ais))),
              child: const Icon(Icons.directions_boat),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.small(
              heroTag: 'download',
              tooltip: 'Descargar zona visible',
              onPressed: _downloadVisible,
              child: const Icon(Icons.download),
            ),
            const SizedBox(height: 8),
            FloatingActionButton(
              heroTag: 'follow',
              tooltip: 'Centrar en el barco',
              backgroundColor: _follow ? Theme.of(context).colorScheme.primary : null,
              foregroundColor: _follow ? Colors.white : null,
              onPressed: () {
                setState(() => _follow = true);
                final lat = s.gps.lat, lon = s.gps.lon;
                if (lat != null && lon != null) {
                  _map.move(LatLng(lat, lon), math.max(_map.camera.zoom, 12));
                }
              },
              child: const Icon(Icons.my_location),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap() {
    final own = (s.gps.lat != null) ? LatLng(s.gps.lat!, s.gps.lon!) : null;
    final targets = s.ais.targets.values.where((t) => t.lat != null).toList();

    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: own ?? const LatLng(39.5, 2.6), // Baleares
        initialZoom: 10,
        minZoom: 3,
        maxZoom: 18,
        onPositionChanged: (camera, hasGesture) {
          if (hasGesture && _follow) setState(() => _follow = false);
        },
      ),
      children: [
        for (final src in _activeSources)
          TileLayer(
            key: ValueKey(src.id),
            urlTemplate: src.urlTemplate,
            userAgentPackageName: 'com.nauticalibre.app',
            tileProvider: _providers.putIfAbsent(
                src.id, () => OfflineTileProvider(s.cache, src)),
            minZoom: src.minZoom.toDouble(),
            maxNativeZoom: src.maxNativeZoom,
          ),
        PolylineLayer(polylines: [
          // Vectores de rumbo: dónde estará cada barco en 6 minutos.
          if (own != null && s.gps.sogKn > 0.5)
            Polyline(
              points: [own, _project(own, s.gps.cog, s.gps.sogKn / 10)],
              color: Colors.black,
              strokeWidth: 2,
            ),
          for (final t in targets)
            if ((t.sog ?? 0) > 0.5 && t.cog != null)
              Polyline(
                points: [
                  LatLng(t.lat!, t.lon!),
                  _project(LatLng(t.lat!, t.lon!), t.cog!, t.sog! / 10),
                ],
                color: t.danger ? Colors.red : Colors.green.shade800,
                strokeWidth: 1.5,
              ),
        ]),
        MarkerLayer(markers: [
          for (final t in targets)
            Marker(
              point: LatLng(t.lat!, t.lon!),
              width: 34,
              height: 34,
              child: GestureDetector(
                onTap: () => showTargetSheet(context, t),
                child: Transform.rotate(
                  angle: t.drawAngle * math.pi / 180,
                  child: Icon(
                    Icons.navigation,
                    size: t.classB ? 22 : 30,
                    color: t.danger
                        ? Colors.red
                        : (t.classB ? Colors.orange.shade800 : Colors.green.shade800),
                    shadows: const [Shadow(color: Colors.white, blurRadius: 3)],
                  ),
                ),
              ),
            ),
          if (own != null)
            Marker(
              point: own,
              width: 44,
              height: 44,
              child: Transform.rotate(
                angle: s.gps.cog * math.pi / 180,
                child: const Icon(Icons.navigation, size: 40, color: Colors.black,
                    shadows: [Shadow(color: Colors.white, blurRadius: 4)]),
              ),
            ),
        ]),
        RichAttributionWidget(
          alignment: AttributionAlignment.bottomLeft,
          attributions: [
            TextSourceAttribution('CC BY 4.0 scne.es (IGN)'),
            TextSourceAttribution('CC BY 4.0 Instituto Hidrográfico de la Marina'),
            TextSourceAttribution('EMODnet Bathymetry'),
            TextSourceAttribution('OpenSeaMap / OpenStreetMap'),
          ],
        ),
      ],
    );
  }

  /// Punto a [nm] millas en el rumbo [cog].
  LatLng _project(LatLng p, double cog, double nm) {
    final r = cog * math.pi / 180;
    final dLat = nm * math.cos(r) / 60;
    final dLon = nm * math.sin(r) / (60 * math.cos(p.latitude * math.pi / 180));
    return LatLng(p.latitude + dLat, p.longitude + dLon);
  }

  Widget _buildTopBar() {
    final danger = s.ais.dangerous;
    final d = s.downloader;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            _chip(Icons.gps_fixed, s.gps.status),
            _chip(Icons.cell_tower, '${s.ais.status} · ${s.ais.targets.length} barcos'),
          ]),
          if (d.running)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${d.label}: ${d.done}/${d.total}',
                            style: const TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(value: d.progress),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: d.cancel),
                ]),
              ),
            ),
          for (final t in danger)
            Card(
              color: Colors.red,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.warning, color: Colors.white),
                title: Text('¡Riesgo de colisión! ${t.label}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(
                    'CPA ${t.cpa!.cpaNm.toStringAsFixed(2)} mn en '
                    '${t.cpa!.tcpaMin.toStringAsFixed(0)} min',
                    style: const TextStyle(color: Colors.white)),
                onTap: () => showTargetSheet(context, t),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text) => Material(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14),
            const SizedBox(width: 4),
            Text(text, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );

  Widget _buildBottomPanel() {
    final lat = s.gps.lat, lon = s.gps.lon;
    Widget cell(String label, String value) => Expanded(
          child: Column(children: [
            Text(label, style: const TextStyle(fontSize: 11)),
            Text(value,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ]),
        );
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              cell('VELOCIDAD', '${s.gps.sogKn.toStringAsFixed(1)} kn'),
              cell('RUMBO', '${s.gps.cog.toStringAsFixed(0).padLeft(3, '0')}°'),
            ]),
            const SizedBox(height: 4),
            Text(
              lat == null ? 'Sin posición' : '${formatLat(lat)}   ${formatLon(lon!)}',
              style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ]),
        ),
      ),
    );
  }
}

String formatLat(double v) => _dm(v.abs(), 2) + (v >= 0 ? ' N' : ' S');
String formatLon(double v) => _dm(v.abs(), 3) + (v >= 0 ? ' E' : ' W');
String _dm(double v, int pad) {
  final d = v.floor();
  final m = (v - d) * 60;
  return "${d.toString().padLeft(pad, '0')}° ${m.toStringAsFixed(3).padLeft(6, '0')}'";
}

/// Ficha de un barco AIS.
void showTargetSheet(BuildContext context, AisTarget t) {
  showModalBottomSheet<void>(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.label, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('MMSI: ${t.mmsi}${t.callsign != null ? '   Indicativo: ${t.callsign}' : ''}'),
            Text('Tipo: ${shipTypeName(t.shipType)} · Clase ${t.classB ? 'B' : 'A'}'),
            if (t.navStatus != null && navStatusNames[t.navStatus] != null)
              Text('Estado: ${navStatusNames[t.navStatus]}'),
            Text('Velocidad: ${t.sog?.toStringAsFixed(1) ?? '-'} kn · '
                'Rumbo: ${t.cog?.toStringAsFixed(0) ?? '-'}°'),
            if (t.destination != null && t.destination!.isNotEmpty)
              Text('Destino: ${t.destination}'),
            if (t.cpa != null) ...[
              const Divider(),
              Text('Distancia: ${t.cpa!.rangeNm.toStringAsFixed(2)} mn · '
                  'Demora: ${t.cpa!.bearing.toStringAsFixed(0)}°'),
              Text(t.cpa!.tcpaMin.isFinite && t.cpa!.tcpaMin > 0
                  ? 'CPA: ${t.cpa!.cpaNm.toStringAsFixed(2)} mn en '
                      '${t.cpa!.tcpaMin.toStringAsFixed(0)} min'
                  : 'Alejándose'),
            ],
            Text('Fuente: ${t.source}', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
  );
}
