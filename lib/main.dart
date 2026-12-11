import 'package:flutter/material.dart';

import 'ais/ais_manager.dart';
import 'charts/offline_tiles.dart';
import 'gps/gps_service.dart';
import 'screens/map_screen.dart';
import 'settings.dart';

/// Objetos compartidos por toda la app.
class AppServices {
  final AppSettings settings;
  final TileCache cache;
  final ChartDownloader downloader;
  final GpsService gps;
  final AisManager ais;
  AppServices(this.settings, this.cache, this.downloader, this.gps, this.ais);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettings();
  await settings.load();
  final cache = TileCache();
  await cache.init();
  cache.maxAge = Duration(days: settings.cacheDays);
  final services = AppServices(
    settings,
    cache,
    ChartDownloader(cache),
    GpsService(),
    AisManager(settings),
  );
  runApp(NauticaApp(services));
}

class NauticaApp extends StatelessWidget {
  final AppServices services;
  const NauticaApp(this.services, {super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Náutica Libre',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0B4F6C),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF0B4F6C),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: MapScreen(services),
    );
  }
}
