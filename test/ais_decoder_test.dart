import 'package:flutter_test/flutter_test.dart';
import 'package:nautica_libre/ais/ais_decoder.dart';
import 'package:nautica_libre/ais/cpa.dart';

void main() {
  test('Clase A, mensaje 1', () {
    final m = AisDecoder().decodeLine(
        r'!AIVDM,1,1,,B,15M67FC000G?ufbE`FepT@3n00Sa,0*5C')!;
    expect(m.type, 1);
    expect(m.mmsi, 366053209);
    expect(m.lat, closeTo(37.802118, 1e-6));
    expect(m.lon, closeTo(-122.341618, 1e-6));
    expect(m.sog, 0.0);
    expect(m.cog, 219.3);
    expect(m.heading, 1);
    expect(m.navStatus, 3);
  });

  test('Clase B, mensaje 18', () {
    final m = AisDecoder().decodeLine(
        r'!AIVDM,1,1,,A,B6CdCm0t3`tba35f@V9faHi7kP06,0*58')!;
    expect(m.type, 18);
    expect(m.mmsi, 423302100);
    expect(m.lat, closeTo(40.005283, 1e-6));
    expect(m.lon, closeTo(53.010997, 1e-6));
    expect(m.sog, 1.4);
    expect(m.cog, 177.0);
  });

  test('Mensaje 5 en dos partes', () {
    final d = AisDecoder();
    expect(
        d.decodeLine(
            '!AIVDM,2,1,1,A,55?MbV02;H;s<HtKR20EHE:0@T4@Dn2222222216L961O5Gf0NSQEp6ClRp8,0*1C'),
        isNull);
    final m = d.decodeLine('!AIVDM,2,2,1,A,88888888880,2*25')!;
    expect(m.type, 5);
    expect(m.mmsi, 351759000);
    expect(m.name, 'EVER DIADEM');
    expect(m.callsign, '3FOF8');
    expect(m.destination, 'NEW YORK');
    expect(m.shipType, 70);
    expect(m.draught, 12.2);
    expect(m.dimBow, 225);
  });

  test('Mensaje 24 partes A y B', () {
    final d = AisDecoder();
    final a = d.decodeLine('!AIVDM,1,1,,A,H42O55i18tMET00000000000000,2*6D')!;
    expect(a.partNo, 0);
    expect(a.name, 'PROGUY');
    final b = d.decodeLine('!AIVDM,1,1,,A,H42O55lti4hhhilD3nink000?050,0*40')!;
    expect(b.partNo, 1);
    expect(b.shipType, 60);
    expect(b.callsign, 'TC6163');
  });

  test('Checksum incorrecto se descarta', () {
    expect(
        AisDecoder().decodeLine(
            r'!AIVDM,1,1,,B,15M67FC000G?ufbE`FepT@3n00Sa,0*5D'),
        isNull);
  });

  test('CPA de dos barcos en rumbo de colisión', () {
    // Nosotros parados; el otro a 2 millas al norte viniendo al sur a 10 nudos.
    final r = computeCpa(
      ownLat: 40.0, ownLon: 0.0, ownSog: 0, ownCog: 0,
      tgtLat: 40.0 + 2 / 60, tgtLon: 0.0, tgtSog: 10, tgtCog: 180,
    );
    expect(r.cpaNm, closeTo(0.0, 0.01));
    expect(r.tcpaMin, closeTo(12.0, 0.1));
  });
}
