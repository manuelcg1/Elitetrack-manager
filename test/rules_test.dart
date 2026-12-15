import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:elite_track/widgets/fleet_map.dart';

import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/app_config.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/dashboard_screen.dart';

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

  test('mostrar una geocerca no enciende las demás', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final fleet = Fleet.instance;
    fleet.geofences = [
      Geofence({'id': 1, 'area': 'CIRCLE (-12 -77, 100)', 'folderId': 5}),
      Geofence({'id': 2, 'area': 'CIRCLE (-12 -77, 100)', 'folderId': 5}),
      Geofence({'id': 3, 'area': 'CIRCLE (-12 -77, 100)'}),
    ];
    fleet.shownGeofenceIds = {};
    await fleet.setGeofencesShown([2], true);
    expect(fleet.shownGeofences.map((g) => g.id), [2]);
    await fleet.setGeofencesShown([1, 2], true);
    expect(fleet.shownGeofenceIds, {1, 2});
    await fleet.setGeofencesShown([2], false);
    expect(fleet.shownGeofenceIds, {1});
    expect(fleet.geofences.first.folderId, 5);
    expect(fleet.geofences.last.folderId, 0);
  });

  test('evento del módulo de Alertas', () {
    final item = AlertItem.fromAlertEvent({
      'alertName': 'Exceso de velocidad 80',
      'type': 'speed',
      'severity': 'high',
      'deviceId': 3,
      'positionId': 55,
      'eventTime': '2026-12-12T15:00:00Z',
    }, 'Unidad 03');
    expect(item.title, 'Exceso de velocidad 80');
    expect(item.level, AlertLevel.critical);
    expect(item.positionId, 55);
    expect(item.deviceName, 'Unidad 03');
  });

  test('Administración solo para administradores', () {
    expect(User({'administrator': false, 'menuKeys': ['reports', 'geofences', 'settings']}).canAdminister, isFalse);
    expect(User({'administrator': true}).canAdminister, isTrue);
  });

  test('la versión visible coincide con pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.split(':')[1].trim().split('+').first, AppConfig.version);
  });

  test('aviso del módulo de Alertas guarda su ubicación', () {
    final r = PushRecord.fromJson(
        PushRecord('Exceso', 'CNJ-129', null, DateTime(2026), positionId: 55, deviceId: 7).toJson());
    expect(r.positionId, 55);
    expect(r.hasLocation, isTrue);
    final item = AlertItem.fromPush(r);
    expect(item.positionId, 55);
    expect(item.deviceId, 7);
  });

  testWidgets('cada motivo se abre y se cierra al tocarlo', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: WhyEliteTrack()))));
    for (final r in WhyEliteTrack.reasons) {
      expect(find.text(r.$3), findsNothing);
      await tester.tap(find.text(r.$2));
      await tester.pumpAndSettle();
      expect(find.text(r.$3), findsOneWidget);
    }
    // Solo el último queda abierto; al tocarlo otra vez se cierra.
    expect(find.text(WhyEliteTrack.reasons.first.$3), findsNothing);
    await tester.tap(find.text(WhyEliteTrack.reasons.last.$2));
    await tester.pumpAndSettle();
    expect(find.text(WhyEliteTrack.reasons.last.$3), findsNothing);
  });

  test('El mapa híbrido pide la clave y no deja vacías las zonas rurales', () {
    expect(AppConfig.hybridEnabled, AppConfig.esriKey.isNotEmpty);
    final [base, detail, labels] = hybridLayers();
    for (final layer in [base, detail, labels]) {
      expect(layer.urlTemplate, contains('token={token}'));
      expect(layer.tileProvider.headers['Referer'], AppConfig.esriReferrer);
    }
    expect(base.maxNativeZoom, 17);
    expect(detail.minZoom, 18);
    expect((labels.tileDimension, labels.zoomOffset), (512, -1));
  });

  test('Sin clave de Esri no se activa el híbrido guardado en el teléfono', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'map_satellite': true});
    await MapStyle.load();
    expect(MapStyle.hybrid.value, AppConfig.hybridEnabled);
    MapStyle.hybrid.value = false;
  });
}
