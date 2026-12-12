import 'package:elite_track/models.dart';

/// Textos en español de los eventos, alineados con la web
/// (web/src/common/util/formatter.js y las plantillas de notificación).
const _eventNames = {
  'deviceOnline': 'Dispositivo en línea',
  'deviceUnknown': 'Estado desconocido',
  'deviceOffline': 'Dispositivo desconectado',
  'deviceInactive': 'Dispositivo inactivo',
  'queuedCommandSent': 'Comando en cola enviado',
  'deviceMoving': 'Dispositivo en movimiento',
  'deviceStopped': 'Dispositivo detenido',
  'deviceOverspeed': 'Exceso de velocidad',
  'deviceFuelDrop': 'Caída de combustible',
  'deviceFuelIncrease': 'Aumento de combustible',
  'commandResult': 'Resultado de comando',
  'geofenceEnter': 'Ingreso a geocerca',
  'geofenceExit': 'Salida de geocerca',
  'alarm': 'Alarma',
  'ignitionOn': 'Encendido',
  'ignitionOff': 'Apagado',
  'maintenance': 'Mantenimiento requerido',
  'textMessage': 'Mensaje de texto',
  'driverChanged': 'Cambio de conductor',
  'media': 'Multimedia',
};

const _alarmNames = {
  'general': 'General',
  'sos': 'SOS',
  'vibration': 'Vibración',
  'movement': 'Movimiento',
  'lowspeed': 'Baja velocidad',
  'overspeed': 'Exceso de velocidad',
  'fallDown': 'Caída',
  'lowPower': 'Batería baja (externa)',
  'lowBattery': 'Batería baja',
  'fault': 'Falla',
  'powerOff': 'Apagado',
  'powerOn': 'Encendido',
  'door': 'Puerta',
  'lock': 'Bloqueo',
  'unlock': 'Desbloqueo',
  'geofence': 'Geocerca',
  'geofenceEnter': 'Ingreso a geocerca',
  'geofenceExit': 'Salida de geocerca',
  'gpsAntennaCut': 'Antena GPS cortada',
  'accident': 'Accidente',
  'tow': 'Remolque',
  'idle': 'Ralentí',
  'highRpm': 'RPM altas',
  'hardAcceleration': 'Aceleración brusca',
  'hardBraking': 'Frenado brusco',
  'hardCornering': 'Giro brusco',
  'laneChange': 'Cambio de carril',
  'fatigueDriving': 'Conducción con fatiga',
  'powerCut': 'Energía desconectada',
  'powerRestored': 'Energía restablecida',
  'jamming': 'Interferencia',
  'temperature': 'Temperatura',
  'parking': 'Estacionamiento',
  'bonnet': 'Capó',
  'footBrake': 'Freno de pie',
  'fuelLeak': 'Fuga de combustible',
  'tampering': 'Manipulación',
  'removing': 'Retiro del equipo',
  'input1On': 'Jammer Detectado',
};

/// Alarmas que se muestran sin el prefijo "Alarma" (igual que standaloneAlarms en la web).
const _standaloneAlarms = {'input1On'};

String alarmName(String alarm) => _alarmNames[alarm] ?? alarm;

String eventTitle(TraccarEvent event) {
  if (event.type == 'alarm') {
    final alarms = (event.alarm ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (alarms.length == 1 && _standaloneAlarms.contains(alarms.first)) {
      return '📡 ${alarmName(alarms.first)}';
    }
    if (alarms.contains('input1On')) {
      return '📡 ${alarms.map(alarmName).join(', ')}';
    }
    if (alarms.isNotEmpty) {
      return 'Alarma: ${alarms.map(alarmName).join(', ')}';
    }
  }
  return _eventNames[event.type] ?? event.type;
}

bool isCritical(TraccarEvent event) =>
    event.type == 'alarm' || event.type == 'deviceOverspeed';

/// Nombres que se muestran para una alerta configurada en la plataforma.
List<String> ruleNames(NotificationRule rule) {
  if (rule.type == 'alarm') {
    if (rule.alarms.isEmpty) return ['Alarmas'];
    return rule.alarms.map(alarmName).toList();
  }
  return [_eventNames[rule.type] ?? rule.type];
}
