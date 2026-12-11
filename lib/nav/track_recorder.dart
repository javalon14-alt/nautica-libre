import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'nav_data.dart';

/// Graba el recorrido del barco a partir del GPS.
class TrackRecorder extends ChangeNotifier {
  final NavStore store;
  TrackRecorder(this.store);

  Track? current;
  bool get recording => current != null;

  void start() {
    if (recording) return;
    final now = DateTime.now();
    current = Track(newId(), 'Recorrido ${fmtDate(now)}', []);
    notifyListeners();
  }

  /// Añade una posición. Descarta puntos muy seguidos para no llenar la memoria:
  /// guarda uno cada 10 metros o, si vamos parados, uno por minuto.
  void addPosition(double lat, double lon, double sogKn) {
    final t = current;
    if (t == null) return;
    final now = DateTime.now();
    if (t.points.isNotEmpty) {
      final last = t.points.last;
      final meters = distanceNm(last.pos, LatLng(lat, lon)) * 1852;
      final secs = now.difference(last.t).inSeconds;
      if (meters < 10 && secs < 60) return;
    }
    t.points.add(TrackPoint(lat, lon, now, sogKn));
    // Guardado periódico por si se cierra la app o se apaga el móvil.
    if (t.points.length % 20 == 0) store.saveTrack(t);
    notifyListeners();
  }

  /// Termina la grabación y la guarda. Devuelve el recorrido (o null si estaba vacío).
  Future<Track?> stop() async {
    final t = current;
    current = null;
    notifyListeners();
    if (t == null) return null;
    if (t.points.length < 2) {
      await store.deleteTrack(t);
      return null;
    }
    await store.saveTrack(t);
    return t;
  }
}
