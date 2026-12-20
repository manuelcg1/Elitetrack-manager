import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/excel.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/period.dart';
import 'package:elite_track/screens/route_screen.dart';
import 'package:elite_track/screens/stops_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';

const _previews = bool.fromEnvironment('PREVIEWS');

/// Cada pedido al servidor de prueba: ruta, desde y hasta.
final _requests = <(String, DateTime, DateTime)>[];

/// Una posición cada 5 minutos: conduce de 8 a 12 y de 14 a 18, y el resto del
/// día queda detenido (la noche es una sola parada).
List<Map<String, dynamic>> _positions(DateTime from, DateTime to) {
  final result = <Map<String, dynamic>>[];
  final zero = DateTime(2026, 1, 1);
  var t = from;
  while (!t.isAfter(to)) {
    final moving = (t.hour >= 8 && t.hour < 12) || (t.hour >= 14 && t.hour < 18);
    final progress = t.hour < 8 || t.hour >= 18
        ? 0.0
        : t.hour < 12
            ? (t.hour - 8 + t.minute / 60) / 4
            : t.hour < 14
                ? 1.0
                : 1 - (t.hour - 14 + t.minute / 60) / 4;
    final drivenToday = t.hour < 8
        ? 0.0
        : t.hour < 12
            ? progress
            : t.hour < 14
                ? 1.0
                : t.hour < 18
                    ? 2 - progress
                    : 2.0;
    result.add({
      'id': t.difference(zero).inMinutes + 1000000,
      'deviceId': 1,
      'fixTime': t.toUtc().toIso8601String(),
      'latitude': -12.16 + .12 * progress,
      'longitude': -77.02 + .03 * progress,
      'speed': moving ? 25.0 : 0.0,
      'course': progress * 90,
      'address': 'Av. Javier Prado Este 1430, San Isidro & <Lima>',
      'attributes': {
        'motion': moving,
        'totalDistance': (daysBetween(zero, t) * 2 + drivenToday) * 50000,
        'raw': 'x' * 50,
      },
    });
    t = t.add(const Duration(minutes: 5));
  }
  return result;
}

Future<http.Response> _server(http.Request request) async {
  final q = request.url.queryParameters;
  if (q['from'] == null) return http.Response('[]', 200);
  final from = DateTime.parse(q['from']!).toLocal(), to = DateTime.parse(q['to']!).toLocal();
  _requests.add((request.url.path, from, to));
  final positions = _positions(from, to);
  final Object data = request.url.path.endsWith('reports/stops')
      ? [
          for (final s in computeStops(positions.map(Position.new).toList()))
            {
              'startTime': s.start.toUtc().toIso8601String(),
              'endTime': s.end.toUtc().toIso8601String(),
              'latitude': s.latitude,
              'longitude': s.longitude,
              'address': s.address,
            }
        ]
      : positions;
  return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
}

void _user({required bool reports}) => TraccarApi.instance.user = User({
      'id': 1,
      'administrator': false,
      'menuKeys': ['map', 'vehicles', if (reports) ...['reports', 'reports.stops', 'reports.replay']],
    });

Widget _app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: Brand.theme(),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _preview(String name) async {
  if (_previews) {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('previews/$name.png'));
  }
}

void main() {
  final period = Period(DateTime(2026, 12, 9, 8), DateTime(2026, 12, 13, 18, 30));
  final device = Device({'id': 1, 'name': 'CNJ-129', 'status': 'online'});
  final saved = <MethodCall>[];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('es');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path);
    messenger.setMockMethodCallHandler(const MethodChannel('site.elitetrack.app/descargas'), (call) async {
      saved.add(call);
      return 'descargas';
    });
    for (final (family, files) in [
      ('Inter', ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold', 'Inter-Bold']),
      ('SpaceGrotesk', ['SpaceGrotesk-Medium', 'SpaceGrotesk-Bold']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(Future.value(ByteData.view(File('assets/fonts/$f.ttf').readAsBytesSync().buffer)));
      }
      await loader.load();
    }
    // El cliente HTTP se crea al usar la API por primera vez: aquí queda el de prueba.
    http.runWithClient(() => TraccarApi.instance, () => MockClient(_server));
    Fleet.instance.devices = {1: device};
  });
  setUp(() {
    _requests.clear();
    saved.clear();
    _user(reports: true);
  });

  test('etiquetas del período', () {
    expect(period.days, 5);
    expect(period.shortLabel, '9 – 13 dic');
    expect(period.longLabel, 'Del mié 9 dic, 08:00 al dom 13 dic, 18:30');
    expect(period.fileLabel, '2026-12-09 a 2026-12-13');
    expect(Period.day(DateTime(2026, 12, 10)).longLabel, 'Jue 10 dic · todo el día');
    expect(Period(DateTime(2026, 12, 10, 9), DateTime(2026, 12, 10, 12)).longLabel,
        'Jue 10 dic · de 09:00 a 12:00');
    expect(Period(DateTime(2026, 11, 28), DateTime(2026, 12, 3)).shortLabel, '28 nov – 3 dic');
  });

  test('el período se pide por días y nunca pasa de la hora actual', () {
    final all = period.chunks(DateTime(2027));
    expect(all.length, 5);
    expect(all.first, (DateTime(2026, 12, 9, 8), DateTime(2026, 12, 10)));
    expect(all.last, (DateTime(2026, 12, 13), DateTime(2026, 12, 13, 18, 31)));
    expect(all.every((c) => c.$2.difference(c.$1) <= const Duration(days: 1)), isTrue);
    final now = DateTime(2026, 12, 11, 10);
    expect(period.chunks(now).last, (DateTime(2026, 12, 11), now));
    expect(period.chunks(DateTime(2026, 12, 1)), isEmpty);
  });

  test('la parada de la noche no se parte en dos a medianoche', () async {
    final stops = await loadStops(1, period, () => true);
    // Con y sin el menú de reportes sale lo mismo.
    _user(reports: false);
    final computed = await loadStops(1, period, () => true);
    expect(computed.map((s) => (s.start, s.end)), stops.map((s) => (s.start, s.end)));
    // Un mediodía por día, cuatro noches y la tarde del último día.
    expect(stops.length, 10);
    expect(stops[1].start, DateTime(2026, 12, 9, 18));
    expect(stops[1].end, DateTime(2026, 12, 10, 7, 55));
    expect(stopsByDay(stops).first.$1, DateTime(2026, 12, 13));
    expect(stopsByDay(stops).first.$2.length, 2);
  });

  test('dos paradas en lugares distintos no se unen', () {
    final a = Stop(DateTime(2026, 12, 9, 22), DateTime(2026, 12, 9, 23, 50), -12, -77, null);
    final b = Stop(DateTime(2026, 12, 10, 0, 10), DateTime(2026, 12, 10, 6), -12.1, -77, null);
    expect(joinStops([[a], [b]]).length, 2);
  });

  test('recorrido de varios días sin repetir la medianoche', () async {
    final route = await loadRoute(1, period, () => true);
    expect(route.map((p) => p.id).toSet().length, route.length);
    expect(route.first.fixTime, period.from);
    expect(route.first.attributes.containsKey('raw'), isFalse);
    final sheets = routeReport('CNJ-129', period, route, const []);
    expect(sheets.first.rows.length, 6);
    expect(sheets.first.rows.last[1], closeTo(500, .5));
    expect(sheets.last.rows.length, route.length);
  });

  test('el Excel se puede leer y conserva los textos', () async {
    final stops = await loadStops(1, period, () => true);
    final route = await loadRoute(1, period, () => true);
    final bytes = await buildExcel(stopsReport('CNJ-129', period, stops));
    final files = ZipDecoder().decodeBytes(bytes);
    final sheet = utf8.decode(files.findFile('xl/worksheets/sheet1.xml')!.content);
    expect(sheet, contains('San Isidro &amp; &lt;Lima&gt;'));
    final routeBytes = await buildExcel(routeReport('CNJ-129', period, route, stops));
    if (_previews) {
      File('test/previews/paradas.xlsx').writeAsBytesSync(bytes);
      File('test/previews/recorrido.xlsx').writeAsBytesSync(routeBytes);
    }
  });

  void phone(WidgetTester tester, [double width = 390, double height = 844]) {
    tester.view.physicalSize = Size(width * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('Paradas: varios días y guardar el Excel sin el menú de reportes', (tester) async {
    phone(tester);
    _user(reports: false);
    final past = Period(addDays(dayOf(DateTime.now()), -5).add(const Duration(hours: 8)),
        addDays(dayOf(DateTime.now()), -1).add(const Duration(hours: 18, minutes: 30)));
    await tester.pumpWidget(_app(StopsScreen(device: device, period: past)));
    await _settle(tester);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('7 días'), findsNothing);
    await _preview('paradas_periodo');
    await tester.tap(find.text('Descargar paradas'));
    await _settle(tester);
    await _preview('descarga');
    await tester.tap(find.text('Guardar en el teléfono'));
    await _settle(tester);
    expect(saved.single.method, 'guardar');
    final name = 'Paradas CNJ-129 ${past.fileLabel}.xlsx';
    expect(saved.single.arguments['nombre'], name);
    expect(File(saved.single.arguments['ruta']).lengthSync(), greaterThan(1000));
    expect(find.text('Guardado en Descargas: $name'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  for (final (width, height) in [(390.0, 844.0), (320.0, 568.0)]) {
    testWidgets('Recorrido: calendario en ${width.toInt()} px', (tester) async {
      phone(tester, width, height);
      await tester.pumpWidget(_app(RouteScreen(device: device)));
      await _settle(tester);
      await tester.tap(find.text('Elegir fechas y horas'));
      await _settle(tester);
      // Ayer y hoy, o solo hoy si es el primer día del mes.
      final now = DateTime.now();
      final first = now.day > 1 ? now.day - 1 : now.day;
      Future<void> tapDay(int day) async {
        final finder = find.text('$day');
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pump();
      }

      await tapDay(first);
      expect(find.text('Elige el último día'), findsOneWidget);
      await tapDay(now.day);
      final button = find.textContaining(RegExp(r'^Ver \d+ días?$'));
      await tester.ensureVisible(button);
      await tester.pump();
      await _preview('calendario_${width.toInt()}');
      _requests.clear();
      await tester.tap(button);
      await _settle(tester);
      expect(_requests.map((r) => r.$2).toSet(),
          {for (var d = first; d <= now.day; d++) DateTime(now.year, now.month, d)});
      await _preview('recorrido_${width.toInt()}');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  test('Recorrido y Paradas siguen las pantallas del rol', () {
    void role(List<String> keys) =>
        TraccarApi.instance.user = User({'id': 1, 'administrator': false, 'menuKeys': keys});
    final fleet = Fleet.instance;
    role(['map', 'reports', 'reports.stops']);
    expect((fleet.canStops, fleet.canRoute, fleet.canSummary), (true, false, false));
    role(['map', 'reports', 'reports.replay', 'reports.summary']);
    expect((fleet.canStops, fleet.canRoute, fleet.canSummary), (false, true, true));
    // Pantalla marcada sin el módulo: el servidor tampoco la acepta.
    role(['map', 'reports.stops']);
    expect(fleet.canStops, isFalse);
    TraccarApi.instance.user = User({'id': 1, 'administrator': true});
    expect((fleet.canStops, fleet.canRoute), (true, true));
  });
}
