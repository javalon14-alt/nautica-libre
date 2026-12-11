import 'package:flutter/material.dart';

import 'ais/ais_manager.dart';
import 'charts/offline_tiles.dart';
import 'gps/gps_service.dart';
import 'nav/nav_data.dart';
import 'nav/route_navigator.dart';
import 'nav/track_recorder.dart';
import 'screens/map_screen.dart';
import 'settings.dart';

/// Objetos compartidos por toda la app.
class AppServices {
  final AppSettings settings;
  final TileCache cache;
  final ChartDownloader downloader;
  final GpsService gps;
  final AisManager ais;
  final NavStore store;
  final TrackRecorder recorder;
  final RouteNavigator navigator;
  AppServices(this.settings, this.cache, this.downloader, this.gps, this.ais,
      this.store, this.recorder, this.navigator);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettings();
  await settings.load();
  final cache = TileCache();
  await cache.init();
  cache.maxAge = Duration(days: settings.cacheDays);
  final store = NavStore();
  await store.init();
  final services = AppServices(
    settings,
    cache,
    ChartDownloader(cache),
    GpsService(),
    AisManager(settings),
    store,
    TrackRecorder(store),
    RouteNavigator(),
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
