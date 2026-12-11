import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'nav_data.dart';

/// Navegación activa por una ruta: punto siguiente, distancia, rumbo y ETA.
class RouteNavigator extends ChangeNotifier {
  NavRoute? route;
  int next = 0; // índice del punto al que vamos
  double? dtw; // distancia al punto (mn)
  double? btw; // rumbo al punto (grados)
  Duration? eta; // tiempo hasta el punto
  Duration? etaEnd; // tiempo hasta el final de la ruta
  bool arrived = false;

  /// Radio de llegada: al entrar en él pasamos al siguiente punto.
  double arrivalNm = 0.05; // unos 90 metros

  bool get active => route != null;
  LatLng? get target => route == null ? null : route!.points[next];
  int get total => route?.points.length ?? 0;

  LatLng? _lastPos;
  double _lastSog = 0;

  void start(NavRoute r, {LatLng? from}) {
    if (r.points.isEmpty) return;
    route = r;
    arrived = false;
    next = 0;
    // Si ya estamos más cerca del segundo punto que del primero, empezamos por él.
    if (from != null && r.points.length > 1 &&
        distanceNm(from, r.points[1]) < distanceNm(from, r.points[0])) {
      next = 1;
    }
    if (from != null) update(from, _lastSog);
    notifyListeners();
  }

  void stop() {
    route = null;
    dtw = btw = null;
    eta = etaEnd = null;
    notifyListeners();
  }

  void skip(int delta) {
    if (route == null) return;
    next = (next + delta).clamp(0, total - 1).toInt();
    arrived = false;
    if (_lastPos != null) update(_lastPos!, _lastSog);
    notifyListeners();
  }

  void update(LatLng pos, double sogKn) {
    _lastPos = pos;
    _lastSog = sogKn;
    final r = route;
    if (r == null) return;
    var d = distanceNm(pos, r.points[next]);
    if (d < arrivalNm) {
      if (next < r.points.length - 1) {
        next++;
        HapticFeedback.mediumImpact();
        d = distanceNm(pos, r.points[next]);
      } else if (!arrived) {
        arrived = true;
        HapticFeedback.heavyImpact();
      }
    }
    dtw = d;
    btw = bearingDeg(pos, r.points[next]);
    final remaining = d + pathLengthNm(r.points.sublist(next));
    if (sogKn > 0.5) {
      eta = Duration(seconds: (d / sogKn * 3600).round());
      etaEnd = Duration(seconds: (remaining / sogKn * 3600).round());
    } else {
      eta = etaEnd = null;
    }
    notifyListeners();
  }
}
