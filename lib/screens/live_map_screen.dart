import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/alerts_screen.dart';
import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/route_screen.dart';
import 'package:elite_track/screens/vehicle_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/widgets/fleet_map.dart';
import 'package:elite_track/widgets/geofence_layer.dart';

/// Mapa en vivo de la flota. Las posiciones llegan por el WebSocket del
/// servidor, así que los marcadores se mueven solos.
class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final _map = MapController();
  final _search = TextEditingController();
  final _fleet = Fleet.instance;
  bool _mapReady = false;
  bool _fitted = false;
  bool _follow = false;
  int? _selected;
  VehicleStatus? _filter;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _fleet.addListener(_onFleet);
    HomeNav.focusDevice.addListener(_onFocus);
  }

  @override
  void dispose() {
    _fleet.removeListener(_onFleet);
    HomeNav.focusDevice.removeListener(_onFocus);
    _search.dispose();
    super.dispose();
  }

  void _onFleet() {
    if (!mounted) return;
    setState(() {});
    if (!_mapReady) return;
    if (!_fitted && _fleet.loaded) {
      _fitAll();
    } else if (_follow && _selected != null) {
      final p = _fleet.positions[_selected];
      if (p != null) _map.move(latLngOf(p), _map.camera.zoom);
    }
    _consumeFocus();
  }

  void _onFocus() => _consumeFocus();

  void _consumeFocus() {
    final id = HomeNav.focusDevice.value;
    if (id == null || !_mapReady) return;
    final p = _fleet.positions[id];
    if (p == null) return;
    HomeNav.focusDevice.value = null;
    setState(() {
      _selected = id;
      _follow = true;
      _filter = null;
      _fitted = true;
    });
    _map.move(latLngOf(p), 16);
  }

  List<Device> get _visible {
    final q = _query.trim().toLowerCase();
    return _fleet.sortedDevices.where((d) {
      if (_filter != null) {
        final s = _fleet.statusOf(d);
        final match = _filter == VehicleStatus.moving
            ? (s == VehicleStatus.moving || s == VehicleStatus.alert)
            : s == _filter;
        if (!match) return false;
      }
      if (q.isEmpty) return true;
      return d.name.toLowerCase().contains(q) || d.subtitle.toLowerCase().contains(q);
    }).toList();
  }

  void _fitAll() {
    final points = [
      for (final d in _visible)
        if (_fleet.positions[d.id]?.hasLocation ?? false) latLngOf(_fleet.positions[d.id]!),
    ];
    if (points.isEmpty) return;
    _fitted = true;
    _follow = false;
    fitPoints(_map, points,
        padding: const EdgeInsets.fromLTRB(50, 170, 50, 220), maxZoom: 15);
  }

  void _select(Device d) {
    final p = _fleet.positions[d.id];
    setState(() {
      _selected = d.id;
      _follow = false;
    });
    if (p != null) _map.move(latLngOf(p), _map.camera.zoom < 14 ? 15 : _map.camera.zoom);
  }

  Future<void> _chooseFilter() async {
    final result = await showModalBottomSheet<Object>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Mostrar en el mapa', style: Brand.title(18)),
            const SizedBox(height: 8),
            _filterOption(context, 'Todos los vehículos', null, _fleet.devices.length),
            for (final s in VehicleStatus.values)
              _filterOption(context, s.label, s, _fleet.count(s) +
                  (s == VehicleStatus.moving ? _fleet.count(VehicleStatus.alert) : 0)),
          ]),
        ),
      ),
    );
    if (result == null) return;
    setState(() => _filter = result is VehicleStatus ? result : null);
    _fitAll();
  }

  Widget _filterOption(BuildContext context, String label, VehicleStatus? s, int count) {
    final selected = _filter == s;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: s?.color ?? Brand.navy,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3)],
        ),
      ),
      title: Text(label,
          style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
      trailing: Text('$count', style: const TextStyle(color: Brand.muted)),
      onTap: () => Navigator.pop(context, s ?? 'all'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final markers = <Marker>[];
    // El seleccionado va al final para dibujarse encima.
    final ordered = [
      ...visible.where((d) => d.id != _selected),
      ...visible.where((d) => d.id == _selected),
    ];
    for (final d in ordered) {
      final p = _fleet.positions[d.id];
      if (p == null || !p.hasLocation) continue;
      markers.add(vehicleMarker(
        device: d,
        position: p,
        status: _fleet.statusOf(d),
        selected: d.id == _selected,
        onTap: () => _select(d),
      ));
    }
    final selected = _selected == null ? null : _fleet.devices[_selected];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Stack(children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: defaultCenter,
            initialZoom: 11,
            maxZoom: mapMaxZoom,
            onMapReady: () => afterMapReady(() {
              if (!mounted) return;
              _mapReady = true;
              if (_fleet.loaded) _fitAll();
              _consumeFocus();
            }),
            onTap: (_, _) => setState(() => _selected = null),
            onPositionChanged: (_, hasGesture) {
              if (hasGesture && _follow) setState(() => _follow = false);
            },
          ),
          children: [
            brandTiles(),
            ...geofenceLayers(_fleet.shownGeofences),
            MarkerLayer(markers: markers),
          ],
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: _searchBox()),
                const SizedBox(width: 10),
                MapButton(
                  icon: BrandIcons.filter,
                  tooltip: 'Filtrar por estado',
                  size: 48,
                  onTap: _chooseFilter,
                ),
              ]),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _statusChip(VehicleStatus.moving,
                      _fleet.count(VehicleStatus.moving) + _fleet.count(VehicleStatus.alert),
                      'en movimiento'),
                  _statusChip(VehicleStatus.stopped, _fleet.count(VehicleStatus.stopped),
                      _fleet.count(VehicleStatus.stopped) == 1 ? 'detenido' : 'detenidos'),
                  _statusChip(VehicleStatus.offline, _fleet.count(VehicleStatus.offline), 'conectando'),
                  if (_fleet.count(VehicleStatus.alert) > 0)
                    _statusChip(VehicleStatus.alert, _fleet.count(VehicleStatus.alert), 'con alerta'),
                ]),
              ),
            ]),
          ),
        ),
        Positioned(
          right: 16,
          bottom: selected == null ? 24 : 250,
          child: Column(children: [
            if (AppConfig.hybridEnabled) ...[
              const HybridButton(),
              const SizedBox(height: 12),
            ],
            if (_fleet.geofences.isNotEmpty) ...[
              GeofenceButton(onTap: () => showGeofenceSheet(context)),
              const SizedBox(height: 12),
            ],
            MapButton(
              icon: BrandIcons.crosshair,
              tooltip: 'Ver toda la flota',
              size: 48,
              onTap: () => setState(_fitAll),
            ),
          ]),
        ),
        const Positioned(left: 8, bottom: 8, child: MapCredit()),
        if (selected != null)
          Align(alignment: Alignment.bottomCenter, child: _panel(selected)),
        if (!_fleet.loaded)
          const Center(child: CircularProgressIndicator()),
      ]),
    );
  }

  Widget _searchBox() => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: Brand.shadow(.14),
        ),
        child: Row(children: [
          const BrandIcon(BrandIcons.search, size: 20, color: Brand.muted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              onSubmitted: (_) {
                final list = _visible;
                if (list.length == 1) {
                  _select(list.first);
                } else {
                  _fitAll();
                }
              },
              textInputAction: TextInputAction.search,
              cursorColor: Brand.greenDark,
              style: const TextStyle(fontSize: 15),
              decoration: const InputDecoration(
                hintText: 'Buscar vehículo o placa',
                hintStyle: TextStyle(color: Brand.muted),
                border: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: () {
                _search.clear();
                setState(() => _query = '');
              },
              child: const BrandIcon(BrandIcons.close, size: 18, color: Brand.muted),
            ),
        ]),
      );

  Widget _statusChip(VehicleStatus s, int count, String label) {
    final active = _filter == s;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: active ? Brand.navy : Colors.white,
        borderRadius: BorderRadius.circular(999),
        elevation: 2,
        shadowColor: Brand.navy.withValues(alpha: .25),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            setState(() => _filter = active ? null : s);
            _fitAll();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: s == VehicleStatus.stopped && active ? Colors.white : s.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text('$count $label',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : Brand.navy)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _panel(Device d) {
    final p = _fleet.positions[d.id];
    final status = _fleet.statusOf(d);
    final alerts = _fleet.alertsFor(d.id);
    final line = status == VehicleStatus.alert && alerts.isNotEmpty
        ? '${alerts.first.title} · ${speedLabel(p?.speedKmh ?? 0)}'
        : status == VehicleStatus.moving
            ? 'En movimiento · ${speedLabel(p?.speedKmh ?? 0)}'
            : status.label;
    return BottomPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconTile(BrandIcons.truck, size: 44, color: status.color, background: status.tint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Brand.title(18)),
              const SizedBox(height: 2),
              Text(line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: status.text)),
            ]),
          ),
          if (_follow)
            const BrandPill('Siguiendo',
                color: Brand.greenDark, background: Brand.movingTint, dot: Brand.moving),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          const BrandIcon(BrandIcons.pin, size: 16, color: Brand.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                '${p?.place ?? 'Sin posición'} · ${ago(p?.fixTime ?? d.lastUpdate)}'
                '${p != null && !p.gpsFix ? ' · última ubicación conocida' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Brand.muted)),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: PanelButton(
              label: 'Detalle',
              primary: true,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => VehicleScreen(deviceId: d.id))),
            ),
          ),
          if (_fleet.canRoute) ...[
            const SizedBox(width: 8),
            Expanded(
              child: PanelButton(
                label: 'Recorrido',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => RouteScreen(device: d))),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: PanelButton(
              label: alerts.isEmpty ? 'Alertas' : 'Alertas (${alerts.length})',
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AlertsScreen(device: d))),
            ),
          ),
        ]),
      ]),
    );
  }
}
