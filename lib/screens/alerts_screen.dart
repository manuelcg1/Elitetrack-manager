import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:elite_track/event_format.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/web_screen.dart';
import 'package:elite_track/traccar_api.dart';

class _AlertItem {
  final String title;
  final String subtitle;
  final DateTime time;
  final int? eventId;
  final bool critical;
  _AlertItem(this.title, this.subtitle, this.time, this.eventId, this.critical);
}

/// Alertas de las últimas 24 horas. Si el perfil tiene "reports" se leen del
/// servidor (como la campana de la web); si no, se muestran los avisos push
/// recibidos en este teléfono.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final _dateFormat = DateFormat('dd/MM HH:mm', 'es');
  List<_AlertItem>? _items;
  String? _note;
  String? _error;

  @override
  void initState() {
    super.initState();
    PushService.instance.received.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    PushService.instance.received.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final api = TraccarApi.instance;
    String? note;
    List<_AlertItem> items;
    try {
      if (api.user?.hasMenu('reports') ?? false) {
        items = await _serverItems(api);
      } else {
        items = await _localItems();
        note = 'Avisos recibidos en este teléfono';
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _note = note;
        _error = null;
      });
    } on ApiException catch (e) {
      if (e.forbidden) {
        final local = await _localItems();
        if (!mounted) return;
        setState(() {
          _items = local;
          _note = 'Avisos recibidos en este teléfono';
          _error = null;
        });
      } else if (mounted) {
        setState(() => _error = e.message);
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo cargar las alertas');
    }
  }

  Future<List<_AlertItem>> _serverItems(TraccarApi api) async {
    final results = await Future.wait([api.events(), api.devices()]);
    final events = results[0] as List<TraccarEvent>;
    final devices = {for (final d in results[1] as List<Device>) d.id: d.name};
    return events
        .map((e) => _AlertItem(
              eventTitle(e),
              devices[e.deviceId] ?? 'Dispositivo ${e.deviceId}',
              (e.eventTime ?? DateTime.now()).toLocal(),
              e.id,
              isCritical(e),
            ))
        .toList();
  }

  Future<List<_AlertItem>> _localItems() async {
    final limit = DateTime.now().subtract(const Duration(days: 7));
    return (await PushHistory.load())
        .where((r) => r.received.isAfter(limit))
        .map((r) => _AlertItem(r.title, r.body, r.received.toLocal(), r.eventId, true))
        .toList();
  }

  void _openLocation(int eventId) {
    navigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => WebScreen(path: 'event/$eventId', title: 'Ubicación de la alerta'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _items == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );
    }
    if (_items == null) return const Center(child: CircularProgressIndicator());
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(_note!, style: Theme.of(context).textTheme.bodySmall),
            ),
          if (_items!.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: Text('Sin alertas en las últimas 24 horas')),
            ),
          for (final item in _items!)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      item.critical ? scheme.errorContainer : scheme.secondaryContainer,
                  child: Icon(
                    item.critical ? Icons.warning_amber_rounded : Icons.notifications,
                    color: item.critical ? scheme.onErrorContainer : scheme.onSecondaryContainer,
                  ),
                ),
                title: Text(item.title),
                subtitle: Text('${item.subtitle}\n${_dateFormat.format(item.time)}'),
                isThreeLine: true,
                trailing: item.eventId == null
                    ? null
                    : IconButton(
                        tooltip: 'Ver ubicación',
                        icon: const Icon(Icons.place_outlined),
                        onPressed: () => _openLocation(item.eventId!),
                      ),
                onTap: item.eventId == null ? null : () => _openLocation(item.eventId!),
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
