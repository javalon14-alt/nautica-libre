import 'package:flutter/material.dart';

import '../main.dart';

class SettingsScreen extends StatefulWidget {
  final AppServices s;
  const SettingsScreen(this.s, {super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _host, _port, _udpPort, _hubKey;
  double? _cacheMb;

  @override
  void initState() {
    super.initState();
    final st = widget.s.settings;
    _host = TextEditingController(text: st.aisHost);
    _port = TextEditingController(text: '${st.aisPort}');
    _udpPort = TextEditingController(text: '${st.aisUdpPort}');
    _hubKey = TextEditingController(text: st.aisHubKey);
    widget.s.cache.sizeMb().then((v) {
      if (mounted) setState(() => _cacheMb = v);
    });
  }

  Future<void> _saveAndRestart() async {
    final st = widget.s.settings;
    st.aisHost = _host.text.trim();
    st.aisPort = int.tryParse(_port.text) ?? st.aisPort;
    st.aisUdpPort = int.tryParse(_udpPort.text) ?? st.aisUdpPort;
    st.aisHubKey = _hubKey.text.trim();
    widget.s.cache.maxAge = Duration(days: st.cacheDays);
    await st.save();
    await widget.s.ais.start();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.s.settings;
    return PopScope(
      onPopInvokedWithResult: (_, __) => _saveAndRestart(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Ajustes')),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            _header('Cartas'),
            SwitchListTile(
              title: const Text('Descarga automática'),
              subtitle: const Text('Baja y actualiza las cartas alrededor del barco'),
              value: st.autoDownload,
              onChanged: (v) => setState(() => st.autoDownload = v),
            ),
            SwitchListTile(
              title: const Text('Balizamiento (OpenSeaMap)'),
              subtitle: const Text('Faros, boyas, balizas y puertos'),
              value: st.showSeamarks,
              onChanged: (v) => setState(() => st.showSeamarks = v),
            ),
            SwitchListTile(
              title: const Text('Profundidades en color'),
              subtitle: const Text('Batimetría EMODnet con la costa oficial del IHM, '
                  'en lugar del mapa IGN'),
              value: st.showDepthColors,
              onChanged: (v) => setState(() => st.showDepthColors = v),
            ),
            ListTile(
              title: const Text('Actualizar cartas cada'),
              trailing: DropdownButton<int>(
                value: st.cacheDays,
                items: const [7, 30, 90, 365]
                    .map((d) => DropdownMenuItem(value: d, child: Text('$d días')))
                    .toList(),
                onChanged: (v) => setState(() => st.cacheDays = v ?? 30),
              ),
            ),
            ListTile(
              title: const Text('Cartas guardadas'),
              subtitle: Text(_cacheMb == null ? 'Calculando…' : '${_cacheMb!.toStringAsFixed(1)} MB'),
              trailing: TextButton(
                child: const Text('Borrar'),
                onPressed: () async {
                  await widget.s.cache.clear();
                  setState(() => _cacheMb = 0);
                },
              ),
            ),
            _header('AIS · receptor a bordo (Wi-Fi)'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Conecta el teléfono a la Wi-Fi del receptor AIS y pon aquí la IP y '
                'el puerto que indica su manual (10110 es el puerto NMEA estándar; '
                'muchos equipos usan 192.168.1.1 y el puerto 2000).',
                style: TextStyle(fontSize: 12),
              ),
            ),
            SwitchListTile(
              title: const Text('Recibir por TCP'),
              value: st.aisTcp,
              onChanged: (v) => setState(() => st.aisTcp = v),
            ),
            if (st.aisTcp)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _host,
                      decoration: const InputDecoration(labelText: 'IP del receptor'),
                      keyboardType: TextInputType.url,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _port,
                      decoration: const InputDecoration(labelText: 'Puerto'),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ]),
              ),
            SwitchListTile(
              title: const Text('Recibir por UDP'),
              value: st.aisUdp,
              onChanged: (v) => setState(() => st.aisUdp = v),
            ),
            if (st.aisUdp)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _udpPort,
                  decoration: const InputDecoration(labelText: 'Puerto UDP'),
                  keyboardType: TextInputType.number,
                ),
              ),
            _header('AIS · por internet'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Usa AISHub. La clave es gratuita para quien comparte los datos de un '
                'receptor AIS propio (aishub.net). Se actualiza una vez por minuto.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            SwitchListTile(
              title: const Text('AIS por internet (AISHub)'),
              value: st.aisHub,
              onChanged: (v) => setState(() => st.aisHub = v),
            ),
            if (st.aisHub)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _hubKey,
                  decoration: const InputDecoration(labelText: 'Clave (username) de AISHub'),
                ),
              ),
            _header('Alarma de colisión'),
            ListTile(
              title: Text('Avisar si pasa a menos de ${st.cpaAlarmNm.toStringAsFixed(1)} millas'),
              subtitle: Slider(
                value: st.cpaAlarmNm,
                min: 0.1,
                max: 3,
                divisions: 29,
                onChanged: (v) => setState(() => st.cpaAlarmNm = v),
              ),
            ),
            ListTile(
              title: Text('…en los próximos ${st.tcpaAlarmMin.toStringAsFixed(0)} minutos'),
              subtitle: Slider(
                value: st.tcpaAlarmMin,
                min: 5,
                max: 60,
                divisions: 11,
                onChanged: (v) => setState(() => st.tcpaAlarmMin = v),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
        child: Text(t,
            style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold)),
      );
}
