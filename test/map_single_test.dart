import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/live_map_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

Future<http.Response> _server(http.Request request) async =>
    request.url.path.endsWith('.png') || RegExp(r'/\d+/\d+/\d+$').hasMatch(request.url.path)
        ? http.Response.bytes(_png, 200, headers: {'content-type': 'image/png'})
        : http.Response('[]', 200);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('es');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.createTempSync('mapa').path);
    TraccarApi.instance.user = User({'id': 1, 'administrator': false, 'menuKeys': ['map']});
  });

  for (final (loadedFirst, fix) in [(true, true), (false, true), (true, false)]) {
    testWidgets('un solo vehículo queda a la vista (flota ${loadedFirst ? 'antes' : 'después'} del mapa'
        '${fix ? '' : ', GPS sin fijar'})', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final fleet = Fleet.instance;
      void load() {
        fleet.devices = {7: Device({'id': 7, 'name': 'CNJ-129', 'status': 'online'})};
        // Caso real: Teltonika con 0 satélites manda valid=false y la última ubicación.
        fleet.positions = {
          7: Position({'id': 70, 'deviceId': 7, 'latitude': -15.84, 'longitude': -70.02, 'valid': fix,
              'attributes': {'sat': fix ? 9 : 0}}),
        };
        fleet.loaded = true;
      }
      fleet.loaded = false;
      fleet.devices = {};
      fleet.positions = {};
      if (loadedFirst) load();
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(theme: Brand.theme(), home: const Scaffold(body: LiveMapScreen())));
        await _settle(tester);
        if (!loadedFirst) {
          load();
          fleet.notifyListeners();
          await _settle(tester);
        }
      }, () => MockClient(_server));
      final camera = MapCamera.of(tester.element(find.byType(TileLayer).first));
      expect(camera.center.latitude, closeTo(-15.84, .05));
      expect(camera.center.longitude, closeTo(-70.02, .05));
      expect(camera.zoom, 15);
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers, hasLength(1));
    });
  }
}
