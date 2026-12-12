import 'package:flutter/material.dart';

import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';

/// Tarjeta "Control del motor". Solo aparece si el vehículo tiene un comando
/// de apagado guardado en la plataforma y asignado al usuario; el servidor
/// vuelve a validar el permiso al enviarlo.
class EngineControl extends StatefulWidget {
  final Device device;
  final Position? position;
  const EngineControl({super.key, required this.device, this.position});

  @override
  State<EngineControl> createState() => _EngineControlState();
}

enum _Step { idle, sending, done }

class _EngineControlState extends State<EngineControl> {
  SavedCommand? _stop;
  SavedCommand? _resume;
  _Step _step = _Step.idle;
  String? _status;
  bool _statusError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final commands = await TraccarApi.instance.savedCommands(widget.device.id);
      if (!mounted) return;
      setState(() {
        _stop = commands.where((c) => c.isEngineStop).firstOrNull;
        _resume = commands.where((c) => c.isEngineResume).firstOrNull;
      });
    } catch (_) {
      // Sin permiso o sin comandos: la tarjeta no aparece.
    }
  }

  Future<void> _send(SavedCommand command, {required bool stop}) async {
    final ok = await _confirm(stop: stop);
    if (ok != true || !mounted) return;
    setState(() {
      _step = _Step.sending;
      _status = null;
    });
    try {
      final queued = await TraccarApi.instance.sendSavedCommand(widget.device.id, command);
      if (!mounted) return;
      final hour = timeOf(DateTime.now());
      setState(() {
        _step = _Step.done;
        _statusError = false;
        _status = queued
            ? 'El equipo está desconectado: el comando se enviará cuando se conecte · $hour'
            : 'Comando enviado al equipo · $hour';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _step = _Step.idle;
        _statusError = true;
        _status = e.forbidden ? 'No tienes permiso para enviar comandos a este vehículo.' : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _step = _Step.idle;
        _statusError = true;
        _status = 'Sin conexión con el servidor. Inténtalo otra vez.';
      });
    }
  }

  Future<bool?> _confirm({required bool stop}) {
    final speed = widget.position?.speedKmh ?? 0;
    final moving = widget.position?.isMoving ?? false;
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconTile(BrandIcons.power,
                  color: stop ? Brand.red : Brand.greenDark,
                  background: stop ? Brand.redTint : Brand.greenTint,
                  size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  stop
                      ? '¿Apagar el motor de ${widget.device.name}?'
                      : '¿Restablecer el motor de ${widget.device.name}?',
                  style: Brand.title(18),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Text(
              stop
                  ? 'Se enviará el comando configurado en la plataforma. El vehículo no podrá volver a encender hasta que se restablezca.'
                  : 'Se enviará el comando configurado en la plataforma para permitir encender el vehículo.',
              style: const TextStyle(fontFamily: Brand.body, fontSize: 14, color: Brand.muted, height: 1.4),
            ),
            if (stop && moving) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Brand.amberTint, borderRadius: BorderRadius.circular(12)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const BrandIcon(BrandIcons.alert, size: 18, color: Brand.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'El vehículo está en movimiento (${speedLabel(speed)}). Apagarlo en marcha puede ser peligroso.',
                      style: const TextStyle(
                          fontFamily: Brand.body, fontSize: 13, color: Brand.amberText, height: 1.35),
                    ),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: stop ? Brand.red : Brand.greenMid,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(stop ? 'Sí, apagar' : 'Sí, restablecer'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stop = _stop;
    if (stop == null) return const SizedBox.shrink();
    final resume = _resume;
    final busy = _step == _Step.sending;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionLabel('Control del motor'),
        BrandCard(
          radius: 16,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : () => _send(stop, stop: true),
                  icon: const BrandIcon(BrandIcons.power, size: 18, color: Colors.white),
                  label: const Text('Apagar motor'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: Brand.red,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              if (resume != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : () => _send(resume, stop: false),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: const Text('Restablecer'),
                  ),
                ),
              ],
            ]),
            if (busy || _status != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                if (busy)
                  const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  BrandIcon(_statusError ? BrandIcons.alert : BrandIcons.shield,
                      size: 16, color: _statusError ? Brand.red : Brand.greenDark),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    busy ? 'Enviando comando…' : _status!,
                    style: TextStyle(
                        fontFamily: Brand.body,
                        fontSize: 13,
                        color: _statusError ? Brand.redText : Brand.muted),
                  ),
                ),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}
