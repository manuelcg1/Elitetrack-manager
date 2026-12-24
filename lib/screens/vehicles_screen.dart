import 'package:flutter/material.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/vehicle_screen.dart';
import 'package:elite_track/theme/brand.dart';

/// Lista de vehículos con búsqueda y filtros por estado.
class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  /// Filtro que puede fijar otra pantalla (por ejemplo, los KPIs de Inicio).
  static final filter = ValueNotifier<VehicleStatus?>(null);

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  final _fleet = Fleet.instance;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _fleet.addListener(_changed);
    VehiclesScreen.filter.addListener(_changed);
  }

  @override
  void dispose() {
    _fleet.removeListener(_changed);
    VehiclesScreen.filter.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  bool _matches(Device d) {
    final f = VehiclesScreen.filter.value;
    if (f != null) {
      final s = _fleet.statusOf(d);
      final ok = f == VehicleStatus.moving
          ? (s == VehicleStatus.moving || s == VehicleStatus.alert)
          : s == f;
      if (!ok) return false;
    }
    final q = _query.trim().toLowerCase();
    return q.isEmpty || d.name.toLowerCase().contains(q) || d.subtitle.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final list = _fleet.sortedDevices.where(_matches).toList();
    final filter = VehiclesScreen.filter.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vehículos'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text('${_fleet.devices.length} en total',
                  style: const TextStyle(fontSize: 13, color: Brand.muted)),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Brand.divider),
            ),
            child: Row(children: [
              const BrandIcon(BrandIcons.search, size: 20, color: Brand.muted),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  cursorColor: Brand.greenDark,
                  decoration: const InputDecoration(
                    hintText: 'Buscar vehículo o placa',
                    hintStyle: TextStyle(color: Brand.muted),
                    border: InputBorder.none,
                    isCollapsed: true,
                  ),
                ),
              ),
            ]),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chip('Todos', null, _fleet.devices.length),
              _chip('En movimiento', VehicleStatus.moving,
                  _fleet.count(VehicleStatus.moving) + _fleet.count(VehicleStatus.alert)),
              _chip('Detenidos', VehicleStatus.stopped, _fleet.count(VehicleStatus.stopped)),
              _chip('Conectando', VehicleStatus.offline, _fleet.count(VehicleStatus.offline)),
              _chip('Con alerta', VehicleStatus.alert, _fleet.count(VehicleStatus.alert)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: RefreshIndicator(
            color: Brand.greenMid,
            onRefresh: _fleet.refresh,
            child: !_fleet.loaded
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? ListView(children: [
                        EmptyState(
                          icon: BrandIcons.truck,
                          title: filter == null && _query.isEmpty
                              ? 'Sin vehículos'
                              : 'Ningún vehículo coincide',
                          text: _fleet.error ??
                              (filter == null && _query.isEmpty
                                  ? 'Tu cuenta aún no tiene vehículos asignados.'
                                  : 'Prueba con otro filtro o búsqueda.'),
                        ),
                      ])
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _card(list[i]),
                      ),
          ),
        ),
      ]),
    );
  }

  Widget _chip(String label, VehicleStatus? status, int count) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: BrandChoice(
          label: '$label  $count',
          selected: VehiclesScreen.filter.value == status,
          onTap: () => VehiclesScreen.filter.value = status,
        ),
      );

  Widget _card(Device d) {
    final status = _fleet.statusOf(d);
    final p = _fleet.positions[d.id];
    final alerts = _fleet.alertsFor(d.id).length;
    final detail = switch (status) {
      VehicleStatus.moving || VehicleStatus.alert => speedLabel(p?.speedKmh ?? 0),
      VehicleStatus.stopped => p?.ignition == true ? 'Motor encendido' : 'Motor apagado',
      VehicleStatus.offline => 'Último reporte ${ago(p?.fixTime ?? d.lastUpdate)}',
    };
    return BrandCard(
      radius: 16,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => VehicleScreen(deviceId: d.id))),
      child: Row(children: [
        IconTile(BrandIcons.truck, size: 46, color: status.color, background: status.tint),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(d.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              if (d.subtitle.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(d.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Brand.muted)),
                ),
              ],
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: status.color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text('${status.label} · $detail',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: status.text, fontWeight: FontWeight.w600)),
              ),
            ]),
          ]),
        ),
        if (alerts > 0) ...[
          const SizedBox(width: 8),
          Container(
            constraints: const BoxConstraints(minWidth: 24),
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            alignment: Alignment.center,
            decoration:
                BoxDecoration(color: Brand.redTint, borderRadius: BorderRadius.circular(12)),
            child: Text('$alerts',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: Brand.redText)),
          ),
        ],
        const SizedBox(width: 4),
        const BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
      ]),
    );
  }
}

/// Hoja para elegir un vehículo (reportes desde "Más").
Future<Device?> pickDevice(BuildContext context, {String title = 'Elige el vehículo', int? current}) {
  final fleet = Fleet.instance;
  return showModalBottomSheet<Device>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .6,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        children: [
          Text(title, style: Brand.title(18)),
          const SizedBox(height: 8),
          if (fleet.devices.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sin vehículos', style: TextStyle(color: Brand.muted)),
            ),
          for (final d in fleet.sortedDevices)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: IconTile(BrandIcons.truck,
                  color: fleet.statusOf(d).color, background: fleet.statusOf(d).tint),
              title: Text(d.name,
                  style: TextStyle(
                      fontWeight: d.id == current ? FontWeight.w700 : FontWeight.w600)),
              subtitle: Text(fleet.statusOf(d).label),
              trailing: const BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
              onTap: () => Navigator.pop(context, d),
            ),
        ],
      ),
    ),
  );
}
