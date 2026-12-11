import 'package:flutter/material.dart';

import '../ais/ais_decoder.dart';
import '../ais/ais_manager.dart';
import 'map_screen.dart';

/// Lista de barcos AIS ordenada por peligro y distancia.
class AisListScreen extends StatelessWidget {
  final AisManager ais;
  const AisListScreen(this.ais, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Barcos AIS')),
      body: ListenableBuilder(
        listenable: ais,
        builder: (context, _) {
          final list = ais.targets.values.toList()
            ..sort((a, b) {
              if (a.danger != b.danger) return a.danger ? -1 : 1;
              final ra = a.cpa?.rangeNm ?? 9999, rb = b.cpa?.rangeNm ?? 9999;
              return ra.compareTo(rb);
            });
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No hay barcos todavía.\n\n${ais.status}\nMensajes recibidos: ${ais.messages}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final t = list[i];
              return ListTile(
                leading: Icon(Icons.directions_boat,
                    color: t.danger ? Colors.red : (t.classB ? Colors.orange : Colors.green)),
                title: Text(t.label),
                subtitle: Text(
                  '${shipTypeName(t.shipType)} · ${t.sog?.toStringAsFixed(1) ?? '-'} kn'
                  '${t.cpa != null ? ' · ${t.cpa!.rangeNm.toStringAsFixed(1)} mn' : ''}',
                ),
                trailing: t.cpa != null && t.cpa!.tcpaMin > 0 && t.cpa!.tcpaMin.isFinite
                    ? Text('CPA ${t.cpa!.cpaNm.toStringAsFixed(2)}\n'
                        '${t.cpa!.tcpaMin.toStringAsFixed(0)} min',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: t.danger ? Colors.red : null))
                    : null,
                onTap: () => showTargetSheet(context, t),
              );
            },
          );
        },
      ),
    );
  }
}
