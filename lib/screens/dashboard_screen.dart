import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/alert_row.dart';
import 'package:elite_track/widgets/elite_logo.dart';
import 'package:elite_track/widgets/fleet_map.dart';

/// Inicio: resumen de la flota de hoy.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ListenableBuilder(
        listenable: Fleet.instance,
        builder: (context, _) => _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final fleet = Fleet.instance;
    final user = TraccarApi.instance.user;
    final vehicles = user?.canSeeVehicles ?? false;
    final top = MediaQuery.of(context).padding.top;
    return RefreshIndicator(
      color: Brand.greenMid,
      onRefresh: fleet.refresh,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(children: [
            Container(
              height: 160 + top,
              color: Brand.navy,
              padding: EdgeInsets.fromLTRB(22, top + 22, 22, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(greeting(),
                        style: const TextStyle(fontSize: 14, color: Brand.onNavyMuted)),
                    const SizedBox(height: 4),
                    Text(vehicles ? 'Tu flota hoy' : 'Tus alertas hoy',
                        style: Brand.title(26, color: Colors.white)),
                  ]),
                ),
                const EliteLogo(size: 44),
              ]),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, top + 100, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (vehicles) ...[
                  _kpis(fleet),
                  const SizedBox(height: 14),
                ],
                if (fleet.error != null && fleet.loaded) ...[
                  _errorBanner(fleet.error!),
                  const SizedBox(height: 14),
                ],
                _alertsCard(fleet),
                if (vehicles) ...[
                  const SizedBox(height: 14),
                  _miniMap(fleet),
                ],
                const SizedBox(height: 18),
                SectionLabel('Últimas alertas',
                    trailing: fleet.todayAlerts.isEmpty
                        ? null
                        : TextButton(
                            onPressed: () => HomeNav.go(HomeTab.alertas),
                            child: const Text('Ver todas')),
                ),
                if (!fleet.loaded)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (fleet.todayAlerts.isEmpty)
                  const BrandCard(
                    radius: 14,
                    child: Row(children: [
                      IconTile(BrandIcons.shield,
                          color: Brand.greenDark, background: Brand.movingTint),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text('Sin alertas hoy. Todo en orden.',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  )
                else
                  for (final a in fleet.todayAlerts.take(4)) ...[
                    AlertRow(a),
                    const SizedBox(height: 8),
                  ],
              ]),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _kpis(Fleet fleet) {
    final total = fleet.devices.length;
    final moving = fleet.count(VehicleStatus.moving) + fleet.count(VehicleStatus.alert);
    final offline = fleet.count(VehicleStatus.offline);
    String v(int n) => fleet.loaded ? '$n' : '–';
    return Row(children: [
      Expanded(
        child: StatBox(
          value: v(total),
          label: 'Vehículos',
          size: 28,
          shadow: true,
          onTap: () => HomeNav.go(HomeTab.vehiculos),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatBox(
          value: v(moving),
          label: 'En movimiento',
          size: 28,
          valueColor: Brand.greenDark,
          shadow: true,
          onTap: () {
            VehiclesScreen.filter.value = VehicleStatus.moving;
            HomeNav.go(HomeTab.vehiculos);
          },
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: StatBox(
          value: v(offline),
          label: 'Sin señal',
          size: 28,
          valueColor: Brand.muted,
          shadow: true,
          onTap: () {
            VehiclesScreen.filter.value = VehicleStatus.offline;
            HomeNav.go(HomeTab.vehiculos);
          },
        ),
      ),
    ]);
  }

  Widget _errorBanner(String text) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Brand.amberTint, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const BrandIcon(BrandIcons.alert, size: 18, color: Brand.amberText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 13, color: Brand.amberText, fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _alertsCard(Fleet fleet) {
    final groups = groupByType(fleet.todayAlerts);
    final total = fleet.todayAlerts.length;
    return BrandCard(
      shadow: true,
      onTap: () => HomeNav.go(HomeTab.alertas),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
            child: Text('Alertas de hoy',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          const Text('Ver todas',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: Brand.greenDark)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Text(fleet.loaded ? '$total' : '–',
              style: Brand.title(40, color: total > 0 ? Brand.red : Brand.greenDark)),
          const SizedBox(width: 14),
          Expanded(
            child: total == 0
                ? Text(fleet.alertsFromPhone ? 'Avisos recibidos en este teléfono' : 'Sin alertas',
                    style: const TextStyle(fontSize: 13, color: Brand.muted))
                : Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final g in groups.take(3))
                      BrandPill('${g.key} ${g.value.length}',
                          color: g.value.first.level.text,
                          background: g.value.first.level.tint),
                  ]),
          ),
        ]),
      ]),
    );
  }

  Widget _miniMap(Fleet fleet) {
    final markers = <Marker>[];
    for (final d in fleet.sortedDevices) {
      final p = fleet.positions[d.id];
      if (p == null || !p.valid) continue;
      markers.add(vehicleMarker(
          device: d, position: p, status: fleet.statusOf(d), showLabel: false));
    }
    final points = markers.map((m) => m.point).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 160,
        child: Stack(children: [
          IgnorePointer(
            child: FlutterMap(
              key: ValueKey(points.length),
              options: MapOptions(
                initialCenter: points.isEmpty ? defaultCenter : points.first,
                initialZoom: 11,
                initialCameraFit: points.length > 1
                    ? CameraFit.coordinates(
                        coordinates: points, padding: const EdgeInsets.all(36), maxZoom: 15)
                    : null,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              ),
              children: [brandTiles(), MarkerLayer(markers: markers)],
            ),
          ),
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(onTap: () => HomeNav.go(HomeTab.mapa)),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                    color: Brand.navy, borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: Brand.green, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  const Text('Ver mapa en vivo',
                      style: TextStyle(
                          color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
          const Positioned(right: 6, bottom: 6, child: IgnorePointer(child: MapCredit())),
        ]),
      ),
    );
  }
}
