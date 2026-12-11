import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../nav/nav_data.dart';

/// Qué quiere hacer el usuario al volver al mapa.
enum NavActionKind { showTrack, newRoute, editRoute, navigateRoute }

class NavAction {
  final NavActionKind kind;
  final Track? track;
  final NavRoute? route;
  const NavAction(this.kind, {this.track, this.route});
}

/// Pide un nombre (para guardar o renombrar).
Future<String?> askName(BuildContext context, String title, String initial) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nombre'),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Guardar')),
      ],
    ),
  );
}

Future<bool> confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('¿Borrar $what?'),
      content: const Text('No se puede deshacer.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
      ],
    ),
  );
  return ok == true;
}

class NavListScreen extends StatelessWidget {
  final NavStore store;
  final int initialTab;
  const NavListScreen(this.store, {this.initialTab = 0, super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Recorridos y rutas'),
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.timeline), text: 'Recorridos'),
            Tab(icon: Icon(Icons.route), text: 'Rutas'),
          ]),
        ),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) => TabBarView(children: [
            _tracks(context),
            _routes(context),
          ]),
        ),
      ),
    );
  }

  Widget _tracks(BuildContext context) {
    if (store.tracks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aún no hay recorridos.\n\nPulsa el botón rojo ⏺ del mapa para empezar a grabar.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: store.tracks.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final t = store.tracks[i];
        return ListTile(
          leading: const Icon(Icons.timeline),
          title: Text(t.name),
          subtitle: Text('${t.lengthNm.toStringAsFixed(1)} mn · ${fmtDuration(t.duration)} · '
              'media ${t.avgSog.toStringAsFixed(1)} kn · máx ${t.maxSog.toStringAsFixed(1)} kn'),
          onTap: () => Navigator.pop(context, NavAction(NavActionKind.showTrack, track: t)),
          trailing: PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'rename') {
                final n = await askName(context, 'Renombrar recorrido', t.name);
                if (n != null && n.isNotEmpty) {
                  t.name = n;
                  await store.saveTrack(t);
                }
              } else if (v == 'route') {
                // Convierte el recorrido en una ruta para repetirlo.
                final r = NavRoute(newId(), 'Ruta de ${t.name}', _simplify(t));
                await store.saveRoute(r);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Creada la ruta "${r.name}" con ${r.points.length} puntos')));
                }
              } else if (v == 'delete') {
                if (await confirmDelete(context, 'este recorrido')) await store.deleteTrack(t);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Renombrar')),
              PopupMenuItem(value: 'route', child: Text('Convertir en ruta')),
              PopupMenuItem(value: 'delete', child: Text('Borrar')),
            ],
          ),
        );
      },
    );
  }

  Widget _routes(BuildContext context) {
    return Stack(children: [
      if (store.routes.isEmpty)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Aún no hay rutas.\n\nPulsa «Nueva ruta» y toca el mapa para poner los puntos.',
              textAlign: TextAlign.center,
            ),
          ),
        )
      else
        ListView.separated(
          padding: const EdgeInsets.only(bottom: 88),
          itemCount: store.routes.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final r = store.routes[i];
            return ListTile(
              leading: const Icon(Icons.route),
              title: Text(r.name),
              subtitle: Text('${r.points.length} puntos · ${r.lengthNm.toStringAsFixed(1)} mn'),
              onTap: () =>
                  Navigator.pop(context, NavAction(NavActionKind.navigateRoute, route: r)),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'nav') {
                    Navigator.pop(context, NavAction(NavActionKind.navigateRoute, route: r));
                  } else if (v == 'rev') {
                    Navigator.pop(context,
                        NavAction(NavActionKind.navigateRoute, route: r.reversed()));
                  } else if (v == 'edit') {
                    Navigator.pop(context, NavAction(NavActionKind.editRoute, route: r));
                  } else if (v == 'rename') {
                    final n = await askName(context, 'Renombrar ruta', r.name);
                    if (n != null && n.isNotEmpty) {
                      r.name = n;
                      await store.saveRoute(r);
                    }
                  } else if (v == 'delete') {
                    if (await confirmDelete(context, 'esta ruta')) await store.deleteRoute(r);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'nav', child: Text('Navegar')),
                  PopupMenuItem(value: 'rev', child: Text('Navegar al revés')),
                  PopupMenuItem(value: 'edit', child: Text('Editar puntos')),
                  PopupMenuItem(value: 'rename', child: Text('Renombrar')),
                  PopupMenuItem(value: 'delete', child: Text('Borrar')),
                ],
              ),
            );
          },
        ),
      Positioned(
        right: 16,
        bottom: 16,
        child: FloatingActionButton.extended(
          heroTag: 'newroute',
          icon: const Icon(Icons.add_location_alt),
          label: const Text('Nueva ruta'),
          onPressed: () => Navigator.pop(context, const NavAction(NavActionKind.newRoute)),
        ),
      ),
    ]);
  }

  /// Reduce un recorrido a unos pocos puntos de ruta (uno cada ~0,3 mn o
  /// en cada cambio de rumbo de más de 25°).
  List<LatLng> _simplify(Track t) {
    final pts = t.latLngs;
    if (pts.length <= 2) return pts;
    final out = [pts.first];
    for (var i = 1; i < pts.length - 1; i++) {
      final last = out.last;
      final d = distanceNm(last, pts[i]);
      if (d < 0.1) continue;
      final turn = (bearingDeg(last, pts[i]) - bearingDeg(pts[i], pts[i + 1])).abs() % 360;
      final bigTurn = turn > 25 && turn < 335;
      if (bigTurn || d > 0.3) out.add(pts[i]);
    }
    out.add(pts.last);
    return out;
  }
}
