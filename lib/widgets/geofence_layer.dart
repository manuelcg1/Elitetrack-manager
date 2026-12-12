import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/theme/brand.dart';

/// Color de la geocerca: el de la plataforma si lo tiene, si no uno de marca.
Color geofenceColor(Geofence g) {
  final hex = g.color?.replaceAll('#', '');
  if (hex != null && (hex.length == 6 || hex.length == 8)) {
    final value = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    if (value != null) return Color(value);
  }
  return switch (g.kind) {
    'circle' => Brand.navy,
    'line' => Brand.amber,
    _ => Brand.greenMid,
  };
}

/// Capas del mapa con las geocercas visibles.
List<Widget> geofenceLayers(List<Geofence> geofences) {
  final polygons = <Polygon>[];
  final circles = <CircleMarker>[];
  final lines = <Polyline>[];
  final labels = <Marker>[];
  for (final g in geofences) {
    final points = g.points.map((p) => LatLng(p.$1, p.$2)).toList();
    if (points.isEmpty) continue;
    final color = geofenceColor(g);
    switch (g.kind) {
      case 'circle':
        circles.add(CircleMarker(
          point: points.first,
          radius: g.radius,
          useRadiusInMeter: true,
          color: color.withValues(alpha: .14),
          borderColor: color,
          borderStrokeWidth: 2,
        ));
      case 'polygon':
        if (points.length < 3) continue;
        polygons.add(Polygon(
          points: points,
          color: color.withValues(alpha: .14),
          borderColor: color,
          borderStrokeWidth: 2,
        ));
      case 'line':
        if (points.length < 2) continue;
        lines.add(Polyline(points: points, color: color, strokeWidth: 4));
    }
    labels.add(Marker(
      point: _labelPoint(points),
      width: 160,
      height: 26,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .92),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: .6)),
            ),
            child: Text(
              g.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontFamily: Brand.body, fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ),
      ),
    ));
  }
  return [
    if (polygons.isNotEmpty) PolygonLayer(polygons: polygons),
    if (circles.isNotEmpty) CircleLayer(circles: circles),
    if (lines.isNotEmpty) PolylineLayer(polylines: lines),
    if (labels.isNotEmpty) MarkerLayer(markers: labels),
  ];
}

LatLng _labelPoint(List<LatLng> points) {
  if (points.length == 1) return points.first;
  var lat = 0.0, lon = 0.0;
  for (final p in points) {
    lat += p.latitude;
    lon += p.longitude;
  }
  return LatLng(lat / points.length, lon / points.length);
}

/// Botón de capas con el número de geocercas visibles.
class GeofenceButton extends StatelessWidget {
  final VoidCallback onTap;
  const GeofenceButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final count = Fleet.instance.shownGeofences.length;
    final active = count > 0;
    return Tooltip(
      message: 'Geocercas',
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: Brand.shadow(.15)),
          child: Material(
            color: active ? Brand.navy : Colors.white,
            shape: active
                ? const CircleBorder(side: BorderSide(color: Brand.green, width: 2))
                : const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                    child: BrandIcon(BrandIcons.layers,
                        size: 20, color: active ? Brand.green : Brand.navy)),
              ),
            ),
          ),
        ),
        if (active)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: Brand.green,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 2),
              ),
              alignment: Alignment.center,
              child: Text('$count',
                  style: const TextStyle(
                      fontFamily: Brand.body,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Brand.navy)),
            ),
          ),
      ]),
    );
  }
}

/// Hoja para mostrar u ocultar las geocercas del usuario, agrupadas por las
/// carpetas de la plataforma, con buscador.
Future<void> showGeofenceSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _GeofenceSheet(),
    );

class _Node {
  final GeofenceFolder? folder;
  final List<_Node> children = [];
  final List<Geofence> geofences = [];
  _Node(this.folder);

  List<int> get allIds => [
        ...geofences.map((g) => g.id),
        for (final c in children) ...c.allIds,
      ];
}

_Node _buildTree(List<GeofenceFolder> folders, List<Geofence> geofences, String query) {
  final root = _Node(null);
  final nodes = {for (final f in folders) f.id: _Node(f)};
  for (final f in folders) {
    final parent = f.parentId != f.id ? nodes[f.parentId] : null;
    (parent ?? root).children.add(nodes[f.id]!);
  }
  for (final g in geofences) {
    (nodes[g.folderId] ?? root).geofences.add(g);
  }
  _Node? filter(_Node node) {
    if (query.isEmpty) return node;
    final folderMatch = node.folder?.name.toLowerCase().contains(query) ?? false;
    final out = _Node(node.folder);
    for (final c in node.children) {
      final kept = folderMatch ? c : filter(c);
      if (kept != null) out.children.add(kept);
    }
    out.geofences.addAll(
        folderMatch ? node.geofences : node.geofences.where((g) => g.name.toLowerCase().contains(query)));
    if (node.folder == null || folderMatch || out.children.isNotEmpty || out.geofences.isNotEmpty) {
      return out;
    }
    return null;
  }

  void sort(_Node n) {
    n.children.sort((a, b) => a.folder!.name.toLowerCase().compareTo(b.folder!.name.toLowerCase()));
    n.children.forEach(sort);
  }

  final result = filter(root)!;
  sort(result);
  return result;
}

class _GeofenceSheet extends StatefulWidget {
  const _GeofenceSheet();

  @override
  State<_GeofenceSheet> createState() => _GeofenceSheetState();
}

class _GeofenceSheetState extends State<_GeofenceSheet> {
  final _search = TextEditingController();
  final _open = <int>{};
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fleet = Fleet.instance;
    return ListenableBuilder(
      listenable: fleet,
      builder: (context, _) {
        final tree = _buildTree(fleet.geofenceFolders, fleet.geofences, _query);
        final allIds = fleet.geofences.map((g) => g.id).toList();
        final shown = fleet.shownGeofenceIds;
        final shownCount = allIds.where(shown.contains).length;
        return SizedBox(
          height: MediaQuery.of(context).size.height * .82,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Brand.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                const IconTile(BrandIcons.layers, color: Brand.greenDark, background: Brand.greenTint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Geocercas', style: Brand.title(18)),
                    Text('$shownCount de ${allIds.length} visibles · asignadas a tu usuario',
                        style: const TextStyle(fontFamily: Brand.body, fontSize: 12, color: Brand.muted)),
                  ]),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context),
                  icon: const BrandIcon(BrandIcons.close, size: 20),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar geocerca o carpeta',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(12),
                    child: BrandIcon(BrandIcons.search, size: 18, color: Brand.muted),
                  ),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          onPressed: () => setState(() {
                            _search.clear();
                            _query = '';
                          }),
                          icon: const BrandIcon(BrandIcons.close, size: 16, color: Brand.muted),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: Brand.bg,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 6),
              if (allIds.isNotEmpty)
                _switchRow(
                  title: _query.isEmpty ? 'Mostrar todas' : 'Mostrar resultados',
                  ids: _query.isEmpty ? allIds : tree.allIds,
                  bold: true,
                ),
              const Divider(color: Brand.divider, height: 1),
              Expanded(
                child: allIds.isEmpty
                    ? const Center(
                        child: Text('No tienes geocercas asignadas.',
                            style: TextStyle(fontFamily: Brand.body, color: Brand.muted)))
                    : tree.allIds.isEmpty
                        ? const Center(
                            child: Text('Sin resultados.',
                                style: TextStyle(fontFamily: Brand.body, color: Brand.muted)))
                        : ListView(
                            padding: EdgeInsets.only(bottom: 16 + MediaQuery.of(context).padding.bottom),
                            children: _rows(tree, 0),
                          ),
              ),
            ]),
          ),
        );
      },
    );
  }

  List<Widget> _rows(_Node node, int depth) {
    final open = _query.isNotEmpty;
    return [
      for (final c in node.children) ...[
        _folderRow(c, depth),
        if (open || _open.contains(c.folder!.id)) ..._rows(c, depth + 1),
      ],
      for (final g in node.geofences) _geofenceRow(g, depth),
    ];
  }

  Widget _switchRow({required String title, required List<int> ids, bool bold = false}) {
    final fleet = Fleet.instance;
    final count = ids.where(fleet.shownGeofenceIds.contains).length;
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(title,
          style: TextStyle(
              fontFamily: Brand.body,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: Brand.navy)),
      value: ids.isNotEmpty && count == ids.length,
      onChanged: ids.isEmpty ? null : (v) => fleet.setGeofencesShown(ids, v),
    );
  }

  Widget _folderRow(_Node node, int depth) {
    final fleet = Fleet.instance;
    final ids = node.allIds;
    final count = ids.where(fleet.shownGeofenceIds.contains).length;
    final expanded = _query.isNotEmpty || _open.contains(node.folder!.id);
    return InkWell(
      onTap: _query.isNotEmpty
          ? null
          : () => setState(() => expanded ? _open.remove(node.folder!.id) : _open.add(node.folder!.id)),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: EdgeInsets.only(left: 4.0 + depth * 18, top: 4, bottom: 4),
        child: Row(children: [
          AnimatedRotation(
            turns: expanded ? .25 : 0,
            duration: const Duration(milliseconds: 150),
            child: const BrandIcon(BrandIcons.chevronRight, size: 16, color: Brand.muted),
          ),
          const SizedBox(width: 8),
          const IconTile(BrandIcons.folder, color: Brand.navy, background: Brand.soft, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(node.folder!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: Brand.body, fontWeight: FontWeight.w700, color: Brand.navy)),
              Text('$count de ${ids.length} visibles',
                  style: const TextStyle(fontFamily: Brand.body, fontSize: 12, color: Brand.muted)),
            ]),
          ),
          Switch(
            value: ids.isNotEmpty && count == ids.length,
            onChanged: ids.isEmpty ? null : (v) => fleet.setGeofencesShown(ids, v),
          ),
        ]),
      ),
    );
  }

  Widget _geofenceRow(Geofence g, int depth) {
    final fleet = Fleet.instance;
    final color = geofenceColor(g);
    return Padding(
      padding: EdgeInsets.only(left: 4.0 + depth * 18 + (depth > 0 ? 24 : 0), top: 2, bottom: 2),
      child: Row(children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .25),
            shape: g.kind == 'circle' ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: g.kind == 'circle' ? null : BorderRadius.circular(3),
            border: Border.all(color: color, width: 2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: Brand.body, fontWeight: FontWeight.w600, color: Brand.navy)),
            Text(
                switch (g.kind) {
                  'circle' => 'Círculo',
                  'line' => 'Ruta',
                  _ => 'Polígono',
                },
                style: const TextStyle(fontFamily: Brand.body, fontSize: 12, color: Brand.muted)),
          ]),
        ),
        Switch(
          value: fleet.shownGeofenceIds.contains(g.id),
          onChanged: (v) => fleet.setGeofencesShown([g.id], v),
        ),
      ]),
    );
  }
}
