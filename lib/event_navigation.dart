import 'package:flutter/material.dart';

import 'package:elite_track/main.dart';
import 'package:elite_track/screens/web_screen.dart';
import 'package:elite_track/traccar_api.dart';

/// Abre la ubicación de una alerta. Antes verifica que el evento exista en el
/// servidor de la app: si no (por ejemplo, un push enviado desde el ensayo),
/// avisa en vez de abrir un mapa vacío.
Future<void> openEventLocation(int eventId) async {
  try {
    final event = await TraccarApi.instance.event(eventId);
    if (event.positionId <= 0) {
      _notice('Esta alerta no tiene una posición registrada.');
      return;
    }
  } on ApiException catch (e) {
    if (e.statusCode == 404 || e.statusCode == 400 || e.forbidden) {
      _notice('Esta alerta no está en ${TraccarApi.instance.baseUri.host}. '
          'Puede venir de otro servidor (por ejemplo, el de pruebas) '
          'o ya no estar disponible.');
      return;
    }
  } catch (_) {
    // Sin conexión: se intenta abrir igual.
  }
  navigatorKey.currentState?.push(MaterialPageRoute(
    builder: (_) => WebScreen(path: 'event/$eventId', title: 'Ubicación de la alerta'),
  ));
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
