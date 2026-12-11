/// Fuentes de cartas. Todas son públicas y gratuitas.
///
/// Para España las cartas electrónicas oficiales del Instituto Hidrográfico
/// de la Marina (ENC S-57/S-63) son de pago y van cifradas, así que esta
/// versión usa:
///  * EMODnet (Comisión Europea): mapa base y batimetría oficial europea,
///    profundidades referidas a la bajamar escorada (LAT). Dominio público.
///  * OpenSeaMap: balizamiento, faros, boyas, puertos (comunitario, ODbL).
///
/// Añadir otra fuente (p. ej. un servidor propio con ENC convertidas) es
/// tan sencillo como añadir otra entrada a [allSources].
class TileSource {
  final String id;
  final String name;
  final String urlTemplate; // {z} {x} {y}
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

  String url(int z, int x, int y) => urlTemplate
      .replaceAll('{z}', '$z')
      .replaceAll('{x}', '$x')
      .replaceAll('{y}', '$y');
}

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

const allSources = [emodnetBase, emodnetDepth, openSeaMap];

/// Identificador HTTP de la app (los servidores lo piden).
const userAgent = 'NauticaLibre/0.1 (app de navegacion personal)';
