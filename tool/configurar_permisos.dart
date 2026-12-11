// Añade los permisos que necesita la app (GPS, internet, red local)
// a los proyectos Android e iOS generados por `flutter create`.
//
// Uso (desde la carpeta del proyecto):  dart run tool/configurar_permisos.dart

import 'dart:io';

void main() {
  var ok = true;
  ok &= _android();
  ok &= _ios();
  stdout.writeln(ok
      ? '\nListo. Ya puedes ejecutar: flutter run'
      : '\nRevisa los avisos de arriba.');
}

bool _android() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) {
    stdout.writeln('⚠ No encuentro $f. ¿Has ejecutado "flutter create ." antes?');
    return false;
  }
  var xml = f.readAsStringSync();
  const perms = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_NETWORK_STATE',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_COARSE_LOCATION',
    'android.permission.WAKE_LOCK',
    'android.permission.FOREGROUND_SERVICE',
    'android.permission.FOREGROUND_SERVICE_LOCATION',
    'android.permission.POST_NOTIFICATIONS',
  ];
  final missing = perms.where((p) => !xml.contains('"$p"')).toList();
  if (missing.isEmpty) {
    stdout.writeln('✓ Android ya tenía los permisos');
    return true;
  }
  final lines = missing.map((p) => '    <uses-permission android:name="$p"/>\n').join();
  final i = xml.indexOf('<application');
  if (i < 0) {
    stdout.writeln('⚠ AndroidManifest.xml con formato inesperado');
    return false;
  }
  xml = xml.substring(0, i) + lines.trimLeft() + '    ' + xml.substring(i);
  f.writeAsStringSync(xml);
  stdout.writeln('✓ Android: añadidos ${missing.length} permisos');
  return true;
}

bool _ios() {
  final f = File('ios/Runner/Info.plist');
  if (!f.existsSync()) {
    stdout.writeln('· No hay carpeta ios (normal si estás en Windows/Linux)');
    return true;
  }
  var plist = f.readAsStringSync();
  const keys = {
    'NSLocationWhenInUseUsageDescription':
        'La app usa el GPS para mostrar la posición del barco en la carta.',
    'NSLocationAlwaysAndWhenInUseUsageDescription':
        'La app usa el GPS para seguir la posición del barco y avisar de colisiones.',
    'NSLocalNetworkUsageDescription':
        'La app se conecta al receptor AIS del barco por Wi-Fi.',
  };
  final sb = StringBuffer();
  var added = 0;
  keys.forEach((k, v) {
    if (!plist.contains('<key>$k</key>')) {
      sb.write('\t<key>$k</key>\n\t<string>$v</string>\n');
      added++;
    }
  });
  // GPS en segundo plano (grabar recorridos con la pantalla apagada).
  if (!plist.contains('<key>UIBackgroundModes</key>')) {
    sb.write('\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>location</string>\n\t</array>\n');
    added++;
  }
  if (added == 0) {
    stdout.writeln('✓ iOS ya tenía los permisos');
    return true;
  }
  final i = plist.lastIndexOf('</dict>');
  if (i < 0) {
    stdout.writeln('⚠ Info.plist con formato inesperado');
    return false;
  }
  plist = plist.substring(0, i) + sb.toString() + plist.substring(i);
  f.writeAsStringSync(plist);
  stdout.writeln('✓ iOS: añadidos $added textos de permiso');
  return true;
}
