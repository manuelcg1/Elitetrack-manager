import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/vehicle_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/alert_row.dart';
import 'package:elite_track/widgets/fleet_map.dart';

/// Ubicación de una alerta en el mapa: dónde estaba el vehículo cuando ocurrió.
class EventScreen extends StatelessWidget {
  final TraccarEvent event;
  final Position position;

  /// Para eventos del módulo de Alertas: título, nivel y hora ya resueltos.
  final AlertItem? alert;

  const EventScreen({super.key, required this.event, required this.position, this.alert});

  @override
  Widget build(BuildContext context) {
    final fleet = Fleet.instance;
    final device = fleet.devices[event.deviceId];
    final item = alert ?? AlertItem.fromEvent(event, device?.name);
    final point = latLngOf(position);
    final canVehicles = TraccarApi.instance.user?.canSeeVehicles ?? false;
    return Scaffold(
      body: Stack(children: [
        FlutterMap(
          options: MapOptions(initialCenter: point, initialZoom: 16, maxZoom: mapMaxZoom),
          children: [
            brandTiles(),
            MarkerLayer(markers: [
              Marker(
                point: point,
                width: 60,
                height: 60,
                child: VehicleDot(
                  status: item.level == AlertLevel.critical
                      ? VehicleStatus.alert
                      : VehicleStatus.moving,
                  course: position.course,
                  size: 34,
                ),
              ),
            ]),
          ],
        ),
        const MapTopBar(title: 'Ubicación de la alerta'),
        const TopMapCredit(),
        Align(
          alignment: Alignment.bottomCenter,
          child: BottomPanel(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 18 + MediaQuery.of(context).padding.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconTile(alertIcon(item),
                    size: 44, color: item.level.color, background: item.level.tint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.title, style: Brand.title(18)),
                    const SizedBox(height: 2),
                    Text(
                      [device?.name ?? 'Vehículo ${event.deviceId}', whenLabel(item.time)].join(' · '),
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600, color: item.level.text),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                const BrandIcon(BrandIcons.pin, size: 16, color: Brand.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(position.place,
                      style: const TextStyle(fontSize: 13, color: Brand.muted)),
                ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const BrandIcon(BrandIcons.speed, size: 16, color: Brand.muted),
                const SizedBox(width: 6),
                Text('Velocidad: ${speedLabel(position.speedKmh)}',
                    style: const TextStyle(fontSize: 13, color: Brand.muted)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                if (device != null && canVehicles) ...[
                  Expanded(
                    child: PanelButton(
                      label: 'Ver vehículo',
                      primary: true,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => VehicleScreen(deviceId: device.id))),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: PanelButton(
                    label: 'Cómo llegar',
                    icon: BrandIcons.navigation,
                    primary: device == null || !canVehicles,
                    onTap: () => launchUrl(
                      Uri.parse('geo:${position.latitude},${position.longitude}'
                          '?q=${position.latitude},${position.longitude}'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
