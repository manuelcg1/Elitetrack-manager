import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/alerts_screen.dart';
import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/route_screen.dart';
import 'package:elite_track/screens/stops_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/alert_row.dart';
import 'package:elite_track/widgets/document_widgets.dart';
import 'package:elite_track/widgets/engine_control.dart';
import 'package:elite_track/widgets/fleet_map.dart';

/// Detalle de un vehículo: dónde está, cómo va hoy y accesos a su recorrido,
/// alertas y paradas.
class VehicleScreen extends StatefulWidget {
  final int deviceId;
  const VehicleScreen({super.key, required this.deviceId});

  @override
  State<VehicleScreen> createState() => _VehicleScreenState();
}

class _VehicleScreenState extends State<VehicleScreen> {
  final _fleet = Fleet.instance;
  final _map = MapController();
  bool _mapReady = false;
  double? _todayMeters;
  Duration? _engineToday;

  @override
  void initState() {
    super.initState();
    _fleet.addListener(_onFleet);
    _loadToday();
  }

  @override
  void dispose() {
    _fleet.removeListener(_onFleet);
    super.dispose();
  }

  void _onFleet() {
    if (!mounted) return;
    setState(() {});
    final p = _fleet.positions[widget.deviceId];
    if (_mapReady && p != null) _map.move(latLngOf(p), _map.camera.zoom);
  }

  Future<void> _loadToday() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final api = TraccarApi.instance;
    try {
      if (_fleet.canSummary) {
        final s = await api.summary(widget.deviceId, from, now);
        if (!mounted) return;
        setState(() {
          _todayMeters = (s?['distance'] as num?)?.toDouble() ?? 0;
          final ms = (s?['engineHours'] as num?)?.toInt();
          _engineToday = ms == null ? null : Duration(milliseconds: ms);
        });
        return;
      }
    } catch (_) {
      // se calcula con las posiciones
    }
    if (!_fleet.canRoute) {
      if (mounted) setState(() => _todayMeters = -1);
      return;
    }
    try {
      final route = await api.route(widget.deviceId, from, now);
      if (!mounted) return;
      setState(() => _todayMeters = routeMeters(route));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final d = _fleet.devices[widget.deviceId];
    if (d == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
            icon: BrandIcons.truck, title: 'Vehículo no disponible'),
      );
    }
    final p = _fleet.positions[d.id];
    final status = _fleet.statusOf(d);
    final alerts = _fleet.alertsFor(d.id);
    final top = MediaQuery.of(context).padding.top;
    final engine = _engineToday != null
        ? durationLabel(_engineToday!)
        : p?.ignition == null
            ? '–'
            : (p!.ignition! ? 'Sí' : 'No');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 290 + top,
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: p != null ? latLngOf(p) : defaultCenter,
                initialZoom: 15,
                maxZoom: mapMaxZoom,
                onMapReady: () => afterMapReady(() => _mapReady = true),
              ),
              children: [
                brandTiles(),
                if (p != null)
                  MarkerLayer(markers: [
                    Marker(
                      point: latLngOf(p),
                      width: 60,
                      height: 60,
                      child: VehicleDot(status: status, course: p.course, size: 34),
                    ),
                  ]),
              ],
            ),
          ),
          Positioned(
            left: 16,
            top: top + 8,
            child: MapButton(
              icon: BrandIcons.chevronLeft,
              tooltip: 'Volver',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          if (AppConfig.hybridEnabled)
            Positioned(right: 16, top: top + 8, child: const HybridButton(size: 44)),
          Positioned(right: 10, top: 226 + top, child: const MapCredit()),
          Positioned.fill(
            top: 262 + top,
            child: Container(
              decoration: const BoxDecoration(
                color: Brand.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 24 + MediaQuery.of(context).padding.bottom),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(d.name, style: Brand.title(26)),
                          const SizedBox(height: 4),
                          Text(
                            [if (d.subtitle.isNotEmpty) d.subtitle, p?.place ?? 'Sin posición']
                                .join(' · '),
                            style: const TextStyle(fontSize: 13, color: Brand.muted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                              'Actualizado ${ago(p?.fixTime ?? d.lastUpdate)}'
                              '${p != null && !p.gpsFix ? ' · última ubicación conocida' : ''}',
                              style: const TextStyle(fontSize: 12, color: Brand.muted)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      BrandPill(status.label, color: status.text, background: status.tint),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: StatBox(value: speedLabel(p?.speedKmh ?? 0), label: 'Velocidad')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatBox(
                        value: _todayMeters == null
                            ? '…'
                            : _todayMeters! < 0
                                ? '–'
                                : kmLabel(_todayMeters!),
                        label: 'Recorrido hoy',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatBox(
                          value: engine,
                          label: _engineToday != null ? 'Motor hoy' : 'Encendido'),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.9,
                    children: [
                      _action(BrandIcons.navigation, 'Seguir en vivo',
                          dark: true, onTap: () => HomeNav.followOnMap(context, d.id)),
                      if (_fleet.canRoute)
                        _action(BrandIcons.route, 'Recorrido',
                            onTap: () => _push(RouteScreen(device: d))),
                      _action(BrandIcons.bell, 'Alertas',
                          badge: alerts.length, onTap: () => _push(AlertsScreen(device: d))),
                      if (_fleet.canStops)
                        _action(BrandIcons.parking, 'Paradas',
                            onTap: () => _push(StopsScreen(device: d))),
                    ],
                  ),
                  if (_fleet.canDocuments) VehicleDocumentsCard(device: d),
                  const SizedBox(height: 16),
                  const SectionLabel('Última alerta'),
                  if (alerts.isEmpty)
                    const BrandCard(
                      radius: 14,
                      child: Row(children: [
                        IconTile(BrandIcons.shield,
                            color: Brand.greenDark, background: Brand.movingTint),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text('Sin alertas hoy',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    )
                  else
                    AlertRow(alerts.first, showDevice: false, relativeTime: false),
                  EngineControl(device: d, position: p),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  Widget _action(BrandIcons icon, String label,
      {bool dark = false, int badge = 0, required VoidCallback onTap}) {
    final fg = dark ? Colors.white : Brand.navy;
    return BrandCard(
      color: dark ? Brand.navy : Colors.white,
      radius: 16,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Stack(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          BrandIcon(icon, size: 24, color: dark ? Brand.green : Brand.navy),
          Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
        ]),
        if (badge > 0)
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              constraints: const BoxConstraints(minWidth: 24),
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(color: Brand.redTint, borderRadius: BorderRadius.circular(12)),
              child: Text('$badge',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: Brand.redText)),
            ),
          ),
      ]),
    );
  }
}

/// Distancia de un recorrido en metros: usa el odómetro de Traccar
/// (totalDistance) y, si falta, suma tramo a tramo.
double routeMeters(List<Position> route) {
  if (route.length < 2) return 0;
  final first = route.first.totalDistance;
  final last = route.last.totalDistance;
  if (first != null && last != null && last >= first) return last - first;
  const distance = Distance();
  var total = 0.0;
  for (var i = 1; i < route.length; i++) {
    total += distance(latLngOf(route[i - 1]), latLngOf(route[i]));
  }
  return total;
}
