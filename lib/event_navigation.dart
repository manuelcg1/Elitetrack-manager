import 'package:flutter/material.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/event_screen.dart';
import 'package:elite_track/traccar_api.dart';

/// Abre la ubicación de una alerta en el mapa nativo. Si el evento no existe en
/// el servidor de la app (por ejemplo, un push enviado desde el ensayo), avisa
/// en vez de abrir un mapa vacío.
Future<void> openEventLocation(int eventId) async {
  final api = TraccarApi.instance;
  try {
    final event = await api.event(eventId);
    if (event.positionId <= 0) {
      _notice('Esta alerta no tiene una posición registrada.');
      return;
    }
    final position = await api.position(event.positionId);
    if (position == null || !position.hasLocation) {
      _notice('No se encontró la posición de esta alerta.');
      return;
    }
    navigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => EventScreen(event: event, position: position),
    ));
  } on ApiException catch (e) {
    if (e.statusCode == 404 || e.statusCode == 400 || e.forbidden) {
      _notice('Esta alerta no está en ${api.baseUri.host}. '
          'Puede venir de otro servidor (por ejemplo, el de pruebas) '
          'o ya no estar disponible.');
    } else {
      _notice(e.message);
    }
  } catch (_) {
    showMessage('Sin conexión con el servidor');
  }
}

/// Abre lo que corresponde a un aviso tocado: la ubicación del evento de
/// Traccar, la de la alerta del módulo de Alertas o, si no trae ubicación, la
/// pestaña Alertas.
Future<void> openPush(PushRecord record) async {
  if (record.positionId != null) {
    final device = record.deviceId == null ? null : Fleet.instance.devices[record.deviceId];
    return openAlertLocation(AlertItem.fromPush(record, deviceName: device?.name));
  }
  if (record.eventId != null) return openEventLocation(record.eventId!);
  HomeNav.go(HomeTab.alertas);
}

/// Abre la ubicación de un evento del módulo de Alertas (por su posición).
Future<void> openAlertLocation(AlertItem item) async {
  try {
    final position = await TraccarApi.instance.position(item.positionId!);
    if (position == null || !position.hasLocation) {
      _notice('No se encontró la posición de esta alerta.');
      return;
    }
    final event = TraccarEvent({
      'id': 0,
      'type': 'alert',
      'deviceId': item.deviceId ?? position.deviceId,
      'positionId': item.positionId,
      'eventTime': item.time.toUtc().toIso8601String(),
    });
    navigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => EventScreen(event: event, position: position, alert: item),
    ));
  } on ApiException catch (e) {
    _notice(e.message);
  } catch (_) {
    showMessage('Sin conexión con el servidor');
  }
}

void _notice(String text) {
  final context = navigatorKey.currentContext;
  if (context == null) {
    showMessage(text);
    return;
  }
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Ubicación no disponible'),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Aceptar')),
      ],
    ),
  );
}
