import 'package:flutter/material.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/alert_row.dart';

enum _Period {
  hoy('Hoy'),
  semana('7 días'),
  mes('30 días');

  final String label;
  const _Period(this.label);

  DateTime get from {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      _Period.hoy => today,
      _Period.semana => today.subtract(const Duration(days: 6)),
      _Period.mes => today.subtract(const Duration(days: 29)),
    };
  }
}

/// Alertas: cuántas hubo por tipo, por vehículo y la lista completa.
/// Con [device] muestra solo las de ese vehículo.
class AlertsScreen extends StatefulWidget {
  final Device? device;
  const AlertsScreen({super.key, this.device});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final _fleet = Fleet.instance;
  _Period _period = _Period.hoy;
  bool _byVehicle = true;
  List<AlertItem>? _items;
  String? _error;
  int _request = 0;

  bool get _live => widget.device == null && _period == _Period.hoy;

  @override
  void initState() {
    super.initState();
    _fleet.addListener(_onFleet);
    _load();
  }

  @override
  void dispose() {
    _fleet.removeListener(_onFleet);
    super.dispose();
  }

  void _onFleet() {
    if (!mounted) return;
    if (_live) {
      setState(() => _items = _fleet.loaded ? _fleet.todayAlerts : null);
    } else {
      setState(() {});
    }
  }

  Future<void> _load() async {
    if (_live) {
      if (_fleet.loaded) await _fleet.loadAlerts();
      if (mounted) setState(() => _items = _fleet.loaded ? _fleet.todayAlerts : null);
      return;
    }
    final request = ++_request;
    setState(() {
      _items = null;
      _error = null;
    });
    try {
      final items = await _fleet.alertsBetween(_period.from, DateTime.now(),
          deviceId: widget.device?.id);
      if (mounted && request == _request) setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && request == _request) setState(() => _error = 'No se pudo cargar las alertas');
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.device;
    final items = _items;
    final fromPhone = _fleet.alertsFromPhone && device == null;
    final showTabs = device == null && !fromPhone && (TraccarApi.instance.user?.canSeeVehicles ?? false);
    return Scaffold(
      appBar: AppBar(
        title: Text(device == null ? 'Alertas' : 'Alertas · ${device.name}'),
      ),
      body: RefreshIndicator(
        color: Brand.greenMid,
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
          children: [
            _segmented(),
            const SizedBox(height: 14),
            if (!fromPhone && _fleet.rulesLoaded) ...[
              _configured(device),
              const SizedBox(height: 14),
            ],
            if (_error != null)
              EmptyState(
                  icon: BrandIcons.alert,
                  title: 'No se pudo cargar',
                  text: _error,
                  action: 'Reintentar',
                  onAction: _load)
            else if (items == null)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _summary(items, fromPhone),
              const SizedBox(height: 16),
              if (items.isEmpty)
                const EmptyState(
                  icon: BrandIcons.shield,
                  title: 'Sin alertas',
                  text: 'No hubo alertas en este período.',
                )
              else ...[
                if (showTabs) ...[
                  _tabs(),
                  const SizedBox(height: 12),
                ],
                if (showTabs && _byVehicle)
                  ..._vehicleRows(items)
                else
                  for (final a in items.take(300)) ...[
                    AlertRow(a, showDevice: device == null, relativeTime: _period == _Period.hoy),
                    const SizedBox(height: 8),
                  ],
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _segmented() => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Brand.soft, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final p in _Period.values)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  if (p == _period) return;
                  setState(() => _period = p);
                  _load();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p == _period ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: p == _period ? Brand.shadow(.1) : null,
                  ),
                  child: Text(p.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: p == _period ? FontWeight.w700 : FontWeight.w500,
                        color: p == _period ? Brand.navy : Brand.muted,
                      )),
                ),
              ),
            ),
        ]),
      );

  /// Tipos de alerta configurados en la plataforma: solo sus eventos se listan.
  Widget _configured(Device? device) {
    final names = _fleet.configuredTypes(deviceId: device?.id);
    return BrandCard(
      radius: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconTile(BrandIcons.shield,
              color: Brand.greenDark, background: Brand.greenTint, size: 32),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Configuradas en la plataforma',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Brand.navy)),
          ),
          Text(names.length == 1 ? '1 tipo' : '${names.length} tipos',
              style: const TextStyle(fontSize: 12, color: Brand.muted)),
        ]),
        const SizedBox(height: 10),
        if (names.isEmpty)
          Text(
            device == null
                ? 'No hay alertas configuradas para tus vehículos.'
                : 'Este vehículo no tiene alertas configuradas.',
            style: const TextStyle(fontSize: 13, color: Brand.muted),
          )
        else ...[
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final n in names) BrandPill(n, color: Brand.greenDark, background: Brand.greenTint),
          ]),
          const SizedBox(height: 8),
          const Text('Solo se muestran los eventos de estas alertas.',
              style: TextStyle(fontSize: 12, color: Brand.muted)),
        ],
      ]),
    );
  }

  Widget _summary(List<AlertItem> items, bool fromPhone) {
    final groups = groupByType(items);
    final max = groups.isEmpty ? 1 : groups.first.value.length;
    return BrandCard(
      shadow: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${items.length}',
              style: Brand.title(40, color: items.isEmpty ? Brand.greenDark : Brand.red)),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(items.length == 1 ? 'alerta' : 'alertas',
                style: const TextStyle(fontSize: 14, color: Brand.muted, fontWeight: FontWeight.w600)),
          ),
        ]),
        if (fromPhone)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Avisos recibidos en este teléfono',
                style: TextStyle(fontSize: 12, color: Brand.muted)),
          ),
        if (groups.isNotEmpty) const SizedBox(height: 14),
        for (final g in groups.take(6)) ...[
          Row(children: [
            Expanded(
              flex: 5,
              child: Text(g.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 6,
              child: LayoutBuilder(
                builder: (context, c) => Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 10,
                    width: (c.maxWidth * g.value.length / max).clamp(6, c.maxWidth),
                    decoration: BoxDecoration(
                      color: g.value.first.level.color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 34,
              child: Text('${g.value.length}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }

  Widget _tabs() => Row(children: [
        BrandChoice(
            label: 'Por vehículo', selected: _byVehicle, onTap: () => setState(() => _byVehicle = true)),
        const SizedBox(width: 8),
        BrandChoice(
            label: 'Todas', selected: !_byVehicle, onTap: () => setState(() => _byVehicle = false)),
      ]);

  List<Widget> _vehicleRows(List<AlertItem> items) {
    final byDevice = <int, List<AlertItem>>{};
    for (final a in items) {
      if (a.deviceId == null) continue;
      byDevice.putIfAbsent(a.deviceId!, () => []).add(a);
    }
    final entries = byDevice.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    final max = entries.isEmpty ? 1 : entries.first.value.length;
    return [
      for (final e in entries) ...[
        BrandCard(
          radius: 14,
          padding: const EdgeInsets.all(14),
          onTap: () {
            final d = _fleet.devices[e.key];
            if (d == null) return;
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => AlertsScreen(device: d)));
          },
          child: Row(children: [
            IconTile(BrandIcons.truck,
                color: e.value.first.level.color, background: e.value.first.level.tint),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_fleet.devices[e.key]?.name ?? e.value.first.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                LayoutBuilder(
                  builder: (context, c) => Container(
                    height: 6,
                    width: (c.maxWidth * e.value.length / max).clamp(6, c.maxWidth),
                    decoration: BoxDecoration(
                      color: e.value.first.level.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(groupByType(e.value).take(2).map((g) => '${g.key} ${g.value.length}').join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Brand.muted)),
              ]),
            ),
            const SizedBox(width: 10),
            Text('${e.value.length}', style: Brand.title(22)),
            const SizedBox(width: 4),
            const BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
          ]),
        ),
        const SizedBox(height: 8),
      ],
    ];
  }
}
