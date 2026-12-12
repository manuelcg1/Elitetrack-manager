import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:elite_track/models.dart';
import 'package:elite_track/traccar_api.dart';

/// Lista simple de vehículos del usuario (la versión completa con mapa en vivo
/// y detalle llega en la etapa 2).
class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  final _dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'es');
  List<Device>? _devices;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final devices = await TraccarApi.instance.devices();
      if (mounted) {
        setState(() {
          _devices = devices;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cargar los vehículos');
    }
  }

  (String, Color) _status(Device device) => switch (device.status) {
        'online' => ('En línea', Colors.green),
        'offline' => ('Desconectado', Colors.red),
        _ => ('Sin datos', Colors.grey),
      };

  @override
  Widget build(BuildContext context) {
    if (_error != null && _devices == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );
    }
    if (_devices == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _devices!.isEmpty ? 1 : _devices!.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          if (_devices!.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: Text('No tienes vehículos asignados')),
            );
          }
          final device = _devices![i];
          final (label, color) = _status(device);
          final last = device.lastUpdate;
          return ListTile(
            leading: Icon(Icons.directions_car, color: color),
            title: Text(device.name),
            subtitle: Text(last == null
                ? label
                : '$label · ${_dateFormat.format(last.toLocal())}'),
          );
        },
      ),
    );
  }
}
