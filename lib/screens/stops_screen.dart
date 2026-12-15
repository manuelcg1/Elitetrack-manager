import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/excel.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/period.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/download_sheet.dart';
import 'package:elite_track/widgets/period_chooser.dart';

/// Reporte de paradas de un vehículo en un período.
class StopsScreen extends StatefulWidget {
  final Device? device;
  final Period? period;
  const StopsScreen({super.key, this.device, this.period});

  static const maxDays = 31;

  @override
  State<StopsScreen> createState() => _StopsScreenState();
}

class _StopsScreenState extends State<StopsScreen> {
  final _fleet = Fleet.instance;
  Device? _device;
  late Period _period = widget.period ?? Period.today();
  List<Stop>? _stops;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _device = widget.device ?? (_fleet.sortedDevices.isEmpty ? null : _fleet.sortedDevices.first);
    _load();
  }

  Future<void> _load() async {
    final device = _device;
    if (device == null) return;
    final request = ++_request;
    bool active() => mounted && request == _request;
    setState(() {
      _stops = null;
      _error = null;
    });
    try {
      final stops = await loadStops(device.id, _period, active);
      if (active()) setState(() => _stops = stops);
    } on ApiException catch (e) {
      if (active()) setState(() => _error = e.message);
    } catch (_) {
      if (active()) setState(() => _error = 'No se pudo cargar las paradas');
    }
  }

  Future<void> _chooseDevice() async {
    final picked = await pickDevice(context, current: _device?.id);
    if (picked == null) return;
    setState(() => _device = picked);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final stops = _stops;
    final total = stops?.fold(Duration.zero, (sum, s) => sum + s.duration) ?? Duration.zero;
    final longest = stops == null || stops.isEmpty
        ? null
        : stops.reduce((a, b) => a.duration >= b.duration ? a : b).duration;
    return Scaffold(
      appBar: AppBar(title: const Text('Paradas')),
      bottomNavigationBar: _device == null || stops == null || stops.isEmpty
          ? null
          : ColoredBox(
              color: Brand.bg,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: DownloadButton(
                    label: 'Descargar paradas',
                    report: 'Paradas',
                    device: _device!.name,
                    period: _period,
                    contents: 'Incluye día, inicio, fin, duración y dirección de cada parada.',
                    sheets: () => stopsReport(_device!.name, _period, stops),
                  ),
                ),
              ),
            ),
      body: _device == null
          ? const EmptyState(icon: BrandIcons.parking, title: 'Sin vehículos')
          : RefreshIndicator(
              color: Brand.greenMid,
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
                children: [
                  BrandCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: _chooseDevice,
                    child: Row(children: [
                      const IconTile(BrandIcons.truck),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Vehículo', style: TextStyle(fontSize: 12, color: Brand.muted)),
                          Text(_device!.name,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      const BrandIcon(BrandIcons.chevronDown, size: 18, color: Brand.muted),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  PeriodChooser(
                    period: _period,
                    maxDays: StopsScreen.maxDays,
                    onChanged: (p) {
                      setState(() => _period = p);
                      _load();
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: StatBox(value: stops == null ? '…' : '${stops.length}', label: 'Paradas')),
                    const SizedBox(width: 8),
                    Expanded(
                        child: StatBox(
                            value: stops == null ? '…' : durationLabel(total), label: 'Detenido')),
                    const SizedBox(width: 8),
                    Expanded(
                        child: StatBox(
                            value: longest == null ? '–' : durationLabel(longest), label: 'La más larga')),
                  ]),
                  const SizedBox(height: 16),
                  if (_error != null)
                    EmptyState(
                        icon: BrandIcons.alert,
                        title: 'No se pudo cargar',
                        text: _error,
                        action: 'Reintentar',
                        onAction: _load)
                  else if (stops == null)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (stops.isEmpty)
                    EmptyState(
                      icon: BrandIcons.parking,
                      title: 'Sin paradas',
                      text: '${_period.longLabel}: no hay paradas registradas.',
                    )
                  else
                    for (final (day, list) in stopsByDay(stops)) ...[
                      SectionLabel(
                        dayLabel(day),
                        trailing: Text(
                            '${list.length} ${list.length == 1 ? 'parada' : 'paradas'} · '
                            '${durationLabel(list.fold(Duration.zero, (sum, s) => sum + s.duration))}',
                            style: const TextStyle(fontSize: 12, color: Brand.muted)),
                      ),
                      for (var i = 0; i < list.length; i++) ...[
                        _row(i + 1, list[i]),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 6),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _row(int n, Stop s) => BrandCard(
        radius: 14,
        padding: const EdgeInsets.all(14),
        onTap: () => launchUrl(
          Uri.parse('geo:${s.latitude},${s.longitude}?q=${s.latitude},${s.longitude}'),
          mode: LaunchMode.externalApplication,
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: Brand.amber, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text('$n',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(
                      '${timeOf(s.start)} – '
                      '${dayOf(s.end) == dayOf(s.start) ? timeOf(s.end) : dayTimeOf(s.end)}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                BrandPill(durationLabel(s.duration),
                    color: Brand.amberText, background: Brand.amberTint),
              ]),
              const SizedBox(height: 4),
              Text(s.address ?? '${s.latitude.toStringAsFixed(5)}, ${s.longitude.toStringAsFixed(5)}',
                  style: const TextStyle(fontSize: 13, color: Brand.muted)),
            ]),
          ),
        ]),
      );
}
