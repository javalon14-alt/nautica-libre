import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Posición propia a partir del GPS del teléfono.
class GpsService extends ChangeNotifier {
  Position? position;
  String status = 'Buscando GPS…';
  StreamSubscription<Position>? _sub;

  double? get lat => position?.latitude;
  double? get lon => position?.longitude;

  /// Velocidad en nudos.
  double get sogKn => ((position?.speed ?? 0) * 1.943844).clamp(0, 99).toDouble();

  /// Rumbo efectivo (COG). Si vamos casi parados, el GPS da rumbos sin sentido.
  double get cog => (position?.heading ?? 0) < 0 ? 0 : (position?.heading ?? 0);

  Future<void> start() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      status = 'Activa la ubicación del teléfono';
      notifyListeners();
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      status = 'Sin permiso de ubicación';
      notifyListeners();
      return;
    }
    status = 'GPS activo';
    _sub = Geolocator.getPositionStream(locationSettings: _settings()).listen((p) {
      position = p;
      notifyListeners();
    }, onError: (_) {
      status = 'Error de GPS';
      notifyListeners();
    });
  }

  /// Ajustes para que el GPS siga funcionando con la pantalla apagada
  /// (necesario para grabar recorridos y para la alarma AIS).
  LocationSettings _settings() {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Náutica Libre',
          notificationText: 'Usando el GPS para la navegación',
          enableWakeLock: true,
        ),
      );
    }
    if (Platform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.otherNavigation,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 0,
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
