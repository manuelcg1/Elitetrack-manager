import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/live_map_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/fleet_map.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

/// Teselas pedidas: zoom/x/y.
final _tiles = <String>[];

Future<http.Response> _server(http.Request request) async {
  final m = RegExp(r'/(\d+)/(\d+)/(\d+)(?:\.png)?$').firstMatch(request.url.path);
  if (m != null) {
    _tiles.add('${m[1]}/${m[2]}/${m[3]}');
    return http.Response.bytes(_png, 200, headers: {'content-type': 'image/png'});
  }
  return http.Response('[]', 200);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Teselas con imagen dibujadas en pantalla.
int _drawn(WidgetTester tester) => tester
    .widgetList<RawImage>(find.descendant(of: find.byType(TileLayer), matching: find.byType(RawImage)))
    .where((i) => i.image != null)
    .length;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('es');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.createTempSync('mapa').path);
    TraccarApi.instance.user = User({'id': 1, 'administrator': true});
    final fleet = Fleet.instance;
    fleet.devices = {
      for (var i = 1; i <= 2; i++) i: Device({'id': i, 'name': 'Unidad $i', 'status': 'online'}),
    };
    // Lejos entre sí: el encuadre de la flota no coincide con la vista inicial.
    fleet.positions = {
      1: Position({'id': 1, 'deviceId': 1, 'latitude': -12.05, 'longitude': -77.04}),
      2: Position({'id': 2, 'deviceId': 2, 'latitude': -15.84, 'longitude': -70.02}),
    };
    fleet.loaded = true;
  });
  setUp(() {
    _tiles.clear();
    PaintingBinding.instance.imageCache.clear();
  });

  testWidgets('la cartografía aparece al entrar, sin mover el mapa', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: Brand.theme(), home: const Scaffold(body: LiveMapScreen())));
      await _settle(tester);
    }, () => MockClient(_server));
    final camera = MapCamera.of(tester.element(find.byType(TileLayer)));
    expect(camera.zoom, lessThan(9));
    expect(_tiles.where((t) => t.startsWith('${camera.zoom.round()}/')), isNotEmpty);
    expect(_drawn(tester), greaterThanOrEqualTo(6));
  });

  for (final hybrid in [false, true]) {
    testWidgets('al acercar al máximo sigue la cartografía (${hybrid ? 'híbrido' : 'calles'})', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      MapStyle.hybrid.value = hybrid;
      addTearDown(() => MapStyle.hybrid.value = false);
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(theme: Brand.theme(), home: const Scaffold(body: LiveMapScreen())));
        await _settle(tester);
        final context = tester.element(find.byType(TileLayer).first);
        MapController.of(context).move(const LatLng(-15.84, -70.02), 23);
        await _settle(tester);
      }, () => MockClient(_server));
      expect(MapCamera.of(tester.element(find.byType(TileLayer).first)).zoom, mapMaxZoom);
      expect(_drawn(tester), greaterThanOrEqualTo(6));
    });
  }
}
