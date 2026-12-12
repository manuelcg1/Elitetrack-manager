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

/// Hoja inferior para mostrar u ocultar las geocercas del usuario.
Future<void> showGeofenceSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _GeofenceSheet(),
    );

class _GeofenceSheet extends StatelessWidget {
  const _GeofenceSheet();

  @override
  Widget build(BuildContext context) {
    final fleet = Fleet.instance;
    return ListenableBuilder(
      listenable: fleet,
      builder: (context, _) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .7),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Brand.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(children: [
                const IconTile(BrandIcons.layers, color: Brand.greenDark, background: Brand.greenTint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Geocercas', style: Brand.title(18)),
                    const Text('Solo las asignadas a tu usuario en la plataforma',
                        style: TextStyle(fontFamily: Brand.body, fontSize: 12, color: Brand.muted)),
                  ]),
                ),
                Switch(
                  value: fleet.geofencesVisible && fleet.shownGeofences.isNotEmpty,
                  onChanged: fleet.geofences.isEmpty ? null : fleet.setGeofencesVisible,
                ),
              ]),
              const SizedBox(height: 8),
              const Divider(color: Brand.divider),
              if (fleet.geofences.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('No tienes geocercas asignadas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: Brand.body, color: Brand.muted)),
                )
              else
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final g in fleet.geofences)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: geofenceColor(g).withValues(alpha: .25),
                            shape: g.kind == 'circle' ? BoxShape.circle : BoxShape.rectangle,
                            border: Border.all(color: geofenceColor(g), width: 2),
                          ),
                        ),
                        title: Text(g.name,
                            style: const TextStyle(
                                fontFamily: Brand.body, fontWeight: FontWeight.w600, color: Brand.navy)),
                        subtitle: Text(
                            switch (g.kind) {
                              'circle' => 'Círculo',
                              'line' => 'Ruta',
                              _ => 'Área',
                            },
                            style: const TextStyle(fontFamily: Brand.body, fontSize: 12, color: Brand.muted)),
                        trailing: Switch(
                          value: fleet.geofencesVisible && !fleet.hiddenGeofences.contains(g.id),
                          onChanged: (v) => fleet.setGeofenceShown(g.id, v),
                        ),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
