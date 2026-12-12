import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/day_chooser.dart';

/// Reporte de paradas de un vehículo en un día.
class StopsScreen extends StatefulWidget {
  final Device? device;
  final DateTime? day;
  const StopsScreen({super.key, this.device, this.day});

  @override
  State<StopsScreen> createState() => _StopsScreenState();
}

class _StopsScreenState extends State<StopsScreen> {
  final _fleet = Fleet.instance;
  Device? _device;
  late DateTime _day = widget.day ?? DateTime.now();
  List<Stop>? _stops;
  String? _error;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _device = widget.device ?? (_fleet.sortedDevices.isEmpty ? null : _fleet.sortedDevices.first);
    _load();
  }

  Future<void> _load() async {
    final device = _device;
    if (device == null) return;
    setState(() {
      _stops = null;
      _error = null;
    });
    final (from, to) = dayRange(_day);
    final api = TraccarApi.instance;
    try {
      List<Stop> stops;
      if (_fleet.canReports) {
        try {
          stops = await api.stops(device.id, from, to);
        } on ApiException catch (e) {
          if (!e.forbidden) rethrow;
          stops = computeStops(await api.route(device.id, from, to));
        }
      } else {
        stops = computeStops(await api.route(device.id, from, to));
      }
      if (mounted) setState(() => _stops = stops);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cargar las paradas');
    }
  }

  Future<void> _export() async {
    final device = _device;
    if (device == null) return;
    setState(() => _exporting = true);
    try {
      final (from, to) = dayRange(_day);
      final bytes = await TraccarApi.instance.stopsExcel(device.id, from, to);
      final dir = await getTemporaryDirectory();
      final name = 'Paradas ${device.name} ${DateFormat('yyyy-MM-dd').format(_day)}.xlsx'
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } on ApiException catch (e) {
      showMessage(e.message);
    } catch (_) {
      showMessage('No se pudo generar el Excel');
    } finally {
      if (mounted) setState(() => _exporting = false);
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
                  DayChooser(
                    day: _day,
                    onChanged: (d) {
                      setState(() => _day = d);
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
                      text: '${dayLabel(_day)}: el vehículo no se detuvo 5 minutos o más.',
                    )
                  else ...[
                    SectionLabel(dayLabel(_day)),
                    for (var i = 0; i < stops.length; i++) ...[
                      _row(i + 1, stops[i]),
                      const SizedBox(height: 8),
                    ],
                  ],
                  if (_fleet.canReports && (stops?.isNotEmpty ?? false)) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _exporting ? null : _export,
                        child: _exporting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Brand.green))
                            : const Row(mainAxisSize: MainAxisSize.min, children: [
                                BrandIcon(BrandIcons.download, size: 18, color: Brand.green, stroke: 2.2),
                                SizedBox(width: 8),
                                Text('Exportar a Excel'),
                              ]),
                      ),
                    ),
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
                  child: Text('${timeOf(s.start)} – ${timeOf(s.end)}',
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
