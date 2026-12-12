import 'package:flutter_test/flutter_test.dart';

import 'package:elite_track/models.dart';

void main() {
  test('alarma solo coincide con los tipos elegidos', () {
    final rule = NotificationRule({
      'type': 'alarm',
      'attributes': {'alarms': 'jamming,sos'},
    });
    expect(rule.matches(TraccarEvent({'type': 'alarm', 'attributes': {'alarm': 'jamming'}})), isTrue);
    expect(rule.matches(TraccarEvent({'type': 'alarm', 'attributes': {'alarm': 'lowBattery'}})), isFalse);
    expect(rule.matches(TraccarEvent({'type': 'ignitionOn'})), isFalse);
  });

  test('tipo sin alarmas coincide por tipo', () {
    final rule = NotificationRule({'type': 'deviceOverspeed'});
    expect(rule.matches(TraccarEvent({'type': 'deviceOverspeed'})), isTrue);
    expect(rule.matches(TraccarEvent({'type': 'deviceOnline'})), isFalse);
  });

  test('geocercas WKT', () {
    final c = Geofence({'area': 'CIRCLE (-12.09 -77.03, 350.5)'});
    expect(c.kind, 'circle');
    expect(c.points, [(-12.09, -77.03)]);
    expect(c.radius, 350.5);
    final p = Geofence({'area': 'POLYGON ((-12.1 -77.0, -12.2 -77.0, -12.2 -77.1, -12.1 -77.0))'});
    expect(p.kind, 'polygon');
    expect(p.points.length, 4);
    final l = Geofence({'area': 'LINESTRING (-12.1 -77.0, -12.3 -76.9)'});
    expect(l.kind, 'line');
    expect(l.points.last, (-12.3, -76.9));
  });

  test('comandos de motor', () {
    expect(SavedCommand({'type': 'engineStop'}).isEngineStop, isTrue);
    expect(SavedCommand({'type': 'engineResume'}).isEngineResume, isTrue);
    expect(SavedCommand({'type': 'custom', 'description': 'Corte de motor'}).isEngineStop, isTrue);
    expect(SavedCommand({'type': 'custom', 'description': 'Restablecer motor'}).isEngineStop, isFalse);
    expect(SavedCommand({'type': 'custom', 'description': 'Reiniciar GPS'}).isEngineStop, isFalse);
  });
}
