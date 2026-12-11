import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ajustes de la app, guardados en el teléfono.
class AppSettings extends ChangeNotifier {
  late SharedPreferences _p;

  // --- AIS ---
  bool aisTcp = false; // receptor a bordo por Wi-Fi (TCP)
  String aisHost = '192.168.1.1';
  int aisPort = 2000;
  bool aisUdp = false; // receptor a bordo por Wi-Fi (UDP)
  int aisUdpPort = 10110;
  bool aisHub = false; // AIS por internet (AISHub)
  String aisHubKey = '';

  // --- Alarma de colisión ---
  double cpaAlarmNm = 0.5;
  double tcpaAlarmMin = 15;

  // --- Cartas ---
  bool autoDownload = true;
  bool showSeamarks = true;
  bool showDepthColors = false;
  int cacheDays = 30; // días antes de volver a bajar una tesela

  // --- Primera ejecución ---
  bool disclaimerAccepted = false;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    aisTcp = _p.getBool('aisTcp') ?? aisTcp;
    aisHost = _p.getString('aisHost') ?? aisHost;
    aisPort = _p.getInt('aisPort') ?? aisPort;
    aisUdp = _p.getBool('aisUdp') ?? aisUdp;
    aisUdpPort = _p.getInt('aisUdpPort') ?? aisUdpPort;
    aisHub = _p.getBool('aisHub') ?? aisHub;
    aisHubKey = _p.getString('aisHubKey') ?? aisHubKey;
    cpaAlarmNm = _p.getDouble('cpaAlarmNm') ?? cpaAlarmNm;
    tcpaAlarmMin = _p.getDouble('tcpaAlarmMin') ?? tcpaAlarmMin;
    autoDownload = _p.getBool('autoDownload') ?? autoDownload;
    showSeamarks = _p.getBool('showSeamarks') ?? showSeamarks;
    showDepthColors = _p.getBool('showDepthColors') ?? showDepthColors;
    cacheDays = _p.getInt('cacheDays') ?? cacheDays;
    disclaimerAccepted = _p.getBool('disclaimerAccepted') ?? false;
  }

  Future<void> save() async {
    await _p.setBool('aisTcp', aisTcp);
    await _p.setString('aisHost', aisHost);
    await _p.setInt('aisPort', aisPort);
    await _p.setBool('aisUdp', aisUdp);
    await _p.setInt('aisUdpPort', aisUdpPort);
    await _p.setBool('aisHub', aisHub);
    await _p.setString('aisHubKey', aisHubKey);
    await _p.setDouble('cpaAlarmNm', cpaAlarmNm);
    await _p.setDouble('tcpaAlarmMin', tcpaAlarmMin);
    await _p.setBool('autoDownload', autoDownload);
    await _p.setBool('showSeamarks', showSeamarks);
    await _p.setBool('showDepthColors', showDepthColors);
    await _p.setInt('cacheDays', cacheDays);
    await _p.setBool('disclaimerAccepted', disclaimerAccepted);
    notifyListeners();
  }
}
