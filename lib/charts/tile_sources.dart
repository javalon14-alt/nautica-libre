/// Fuentes de cartas. Todas son públicas y gratuitas.
///
/// Para España las cartas electrónicas oficiales del Instituto Hidrográfico
/// de la Marina (ENC S-57/S-63) son de pago y van cifradas, así que esta
/// versión usa:
///  * IGN (Instituto Geográfico Nacional): mapa base nítido de España. CC BY 4.0.
///  * IHM (Instituto Hidrográfico de la Marina): línea de costa oficial sacada
///    de sus cartas electrónicas (servicio WMS). CC BY 4.0.
///  * EMODnet (Comisión Europea): profundidades en color. Dominio público.
///  * OpenSeaMap: balizamiento, faros, boyas, puertos (comunitario, ODbL).
///
/// Añadir otra fuente (p. ej. un servidor propio con ENC convertidas) es
/// tan sencillo como añadir otra entrada a [allSources].
class TileSource {
  final String id;
  final String name;
  final String urlTemplate; // {z} {x} {y}  ·  o {bbox} para servicios WMS
  final int minZoom;
  final int maxNativeZoom;
  final bool overlay; // capa transparente sobre la base
  final String attribution;
  /// Zoom máximo que se descarga para uso sin conexión.
  final int maxOfflineZoom;

  const TileSource({
    required this.id,
    required this.name,
    required this.urlTemplate,
    this.minZoom = 0,
    required this.maxNativeZoom,
    this.overlay = false,
    required this.attribution,
    required this.maxOfflineZoom,
  });

  String url(int z, int x, int y) {
    if (urlTemplate.contains('{bbox}')) {
      // Servicio WMS: pedimos el rectángulo de la tesela en Web Mercator.
      const origin = 20037508.342789244;
      final size = 2 * origin / (1 << z);
      final minX = -origin + x * size;
      final maxY = origin - y * size;
      final bbox = '${minX.toStringAsFixed(2)},${(maxY - size).toStringAsFixed(2)},'
          '${(minX + size).toStringAsFixed(2)},${maxY.toStringAsFixed(2)}';
      return urlTemplate.replaceAll('{bbox}', bbox);
    }
    return urlTemplate
        .replaceAll('{z}', '$z')
        .replaceAll('{x}', '$x')
        .replaceAll('{y}', '$y');
  }
}

const ignBase = TileSource(
  id: 'ign_base',
  name: 'Mapa base IGN',
  urlTemplate: 'https://www.ign.es/wmts/ign-base?service=WMTS&request=GetTile'
      '&version=1.0.0&Format=image/png&layer=IGNBaseTodo&style=default'
      '&tilematrixset=GoogleMapsCompatible&TileMatrix={z}&TileRow={y}&TileCol={x}',
  maxNativeZoom: 18,
  attribution: 'CC BY 4.0 scne.es (IGN)',
  maxOfflineZoom: 16,
);

const ihmCoast = TileSource(
  id: 'ihm_costa',
  name: 'Línea de costa IHM',
  urlTemplate: 'https://ideihm.covam.es/ihm-inspire/wms-hidrografia-p?SERVICE=WMS'
      '&REQUEST=GetMap&VERSION=1.3.0'
      '&LAYERS=HY.PhysicalWaters.LandWaterBoundary,HY.PhysicalWaters.ManMadeObject.ShorelineConstruction'
      '&STYLES=&FORMAT=image/png&TRANSPARENT=TRUE&CRS=EPSG:3857'
      '&WIDTH=256&HEIGHT=256&BBOX={bbox}',
  minZoom: 8,
  maxNativeZoom: 18,
  overlay: true,
  attribution: 'CC BY 4.0 Instituto Hidrográfico de la Marina',
  maxOfflineZoom: 16,
);

const emodnetBase = TileSource(
  id: 'emodnet_base',
  name: 'Mapa base EMODnet',
  urlTemplate:
      'https://tiles.emodnet-bathymetry.eu/2020/baselayer/web_mercator/{z}/{x}/{y}.png',
  maxNativeZoom: 15,
  attribution: 'EMODnet Bathymetry Consortium',
  maxOfflineZoom: 14,
);

const emodnetDepth = TileSource(
  id: 'emodnet_depth',
  name: 'Profundidades en color (EMODnet)',
  urlTemplate:
      'https://tiles.emodnet-bathymetry.eu/latest/mean_atlas_land/web_mercator/{z}/{x}/{y}.png',
  maxNativeZoom: 15,
  attribution: 'EMODnet Bathymetry Consortium',
  maxOfflineZoom: 13,
);

const openSeaMap = TileSource(
  id: 'openseamap',
  name: 'Balizamiento OpenSeaMap',
  urlTemplate: 'https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png',
  minZoom: 6,
  maxNativeZoom: 18,
  overlay: true,
  attribution: 'OpenSeaMap / colaboradores de OpenStreetMap',
  maxOfflineZoom: 16,
);

const allSources = [ignBase, emodnetBase, emodnetDepth, ihmCoast, openSeaMap];

/// Identificador HTTP de la app (los servidores lo piden).
const userAgent = 'NauticaLibre/0.1 (app de navegacion personal)';
