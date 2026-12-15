import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/alerts_screen.dart';
import 'package:elite_track/screens/dashboard_screen.dart';
import 'package:elite_track/screens/live_map_screen.dart';
import 'package:elite_track/screens/stops_screen.dart';
import 'package:elite_track/screens/vehicle_screen.dart';
import 'package:elite_track/screens/login_screen.dart';
import 'package:elite_track/screens/manual_screen.dart';
import 'package:elite_track/screens/more_screen.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/widgets/geofence_layer.dart';
import 'package:elite_track/traccar_api.dart';

/// Vista previa de las pantallas con datos de ejemplo (sin servidor ni mapa).
/// Genera imágenes en test/previews para revisar el diseño:
///   flutter test test/screens_preview_test.dart --update-goldens --dart-define=PREVIEWS=true
/// Sin PREVIEWS se omite (depende de la hora y de la red).
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Inter', [
    'Inter-Regular.ttf',
    'Inter-Medium.ttf',
    'Inter-SemiBold.ttf',
    'Inter-Bold.ttf',
  ]);
  await load('SpaceGrotesk', ['SpaceGrotesk-Medium.ttf', 'SpaceGrotesk-Bold.ttf']);
}

void _sampleData() {
  TraccarApi.instance.user = User({
    'id': 1,
    'name': 'Manuel Chávez',
    'email': 'demo@elitetrack.site',
    'administrator': false,
    'menuKeys': ['map', 'vehicles', 'alerts'],
    'attributes': {},
  });
  final now = DateTime.now().toUtc();
  Map<String, dynamic> pos(int id, double speedKn, {bool motion = true}) => {
        'id': id * 10,
        'deviceId': id,
        'latitude': -12.09 + id * .01,
        'longitude': -77.03 + id * .01,
        'speed': speedKn,
        'course': 40.0 * id,
        'fixTime': now.subtract(Duration(seconds: 10 * id)).toIso8601String(),
        'address': 'Av. Javier Prado Este ${1400 + id * 10}, San Isidro',
        'attributes': {'motion': motion, 'ignition': motion},
      };
  final fleet = Fleet.instance;
  fleet.devices = {
    for (final d in [
      {'id': 1, 'name': 'Unidad 01', 'status': 'online', 'model': 'ABC-123'},
      {'id': 2, 'name': 'Unidad 02', 'status': 'online', 'model': 'V3X-812'},
      {'id': 3, 'name': 'Unidad 03', 'status': 'online', 'model': 'B7K-450'},
      {'id': 4, 'name': 'Furgoneta reparto', 'status': 'offline', 'model': 'C2M-991'},
      {'id': 5, 'name': 'Camión 05', 'status': 'online'},
    ])
      d['id'] as int: Device({...d, 'lastUpdate': now.toIso8601String()}),
  };
  fleet.positions = {
    1: Position(pos(1, 26)),
    2: Position(pos(2, 0, motion: false)),
    3: Position(pos(3, 31)),
    4: Position(pos(4, 0, motion: false)),
    5: Position(pos(5, 40)),
  };
  AlertItem alert(String title, int device, int minutes, AlertLevel level) => AlertItem(
        title: title,
        type: title,
        deviceId: device,
        deviceName: fleet.devices[device]!.name,
        time: DateTime.now().subtract(Duration(minutes: minutes)),
        eventId: 100 + minutes,
        level: level,
      );
  fleet.todayAlerts = [
    alert('Jammer Detectado', 3, 4, AlertLevel.critical),
    alert('Exceso de velocidad', 1, 22, AlertLevel.warning),
    alert('Jammer Detectado', 3, 75, AlertLevel.critical),
    alert('Exceso de velocidad', 5, 130, AlertLevel.warning),
    alert('Energía desconectada', 2, 200, AlertLevel.critical),
  ];
  fleet.geofenceFolders = [
    GeofenceFolder(10, 'Clientes', 0),
    GeofenceFolder(11, 'Lima Sur', 10),
    GeofenceFolder(12, 'Almacenes', 0),
  ];
  fleet.geofences = [
    Geofence({'id': 1, 'name': 'Almacén central', 'area': 'POLYGON ((-12.08 -77.04, -12.09 -77.04, -12.09 -77.03, -12.08 -77.04))', 'folderId': 12}),
    Geofence({'id': 2, 'name': 'Cliente San Isidro', 'area': 'CIRCLE (-12.095 -77.03, 400)', 'folderId': 10}),
    Geofence({'id': 3, 'name': 'Cliente Chorrillos', 'area': 'CIRCLE (-12.16 -77.02, 300)', 'folderId': 11}),
    Geofence({'id': 4, 'name': 'Ruta Panamericana', 'area': 'LINESTRING (-12.1 -77.0, -12.2 -76.95)'}),
  ];
  fleet.shownGeofenceIds = {2};
  fleet.loaded = true;
}

Widget _app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Brand.theme(),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path);
    await initializeDateFormatting('es');
    await _loadFonts();
  });
  setUp(_sampleData);

  final screens = <String, Widget Function()>{
    'login': () => const LoginScreen(),
    'vehiculos': () => const VehiclesScreen(),
    'alertas': () => const AlertsScreen(),
    'mas': () => const MoreScreen(),
    'soporte': () => const SupportScreen(),
    'manual': () => const ManualScreen(),
    'inicio': () => const Scaffold(body: DashboardScreen()),
    'detalle': () => const VehicleScreen(deviceId: 3),
    'mapa': () => const Scaffold(body: LiveMapScreen()),
    'paradas': () => StopsScreen(device: Fleet.instance.devices[3]),
  };

  testWidgets('Pantalla geocercas', skip: !const bool.fromEnvironment('PREVIEWS'), (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(onPressed: () => showGeofenceSheet(context), child: const Text('abrir')),
        ),
      ),
    )));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clientes'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('previews/geocercas.png'));
  });

  testWidgets('Pantalla manual abierto', skip: !const bool.fromEnvironment('PREVIEWS'), (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const ManualScreen()));
    await tester.tap(find.text('Mapa en vivo y geocercas'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('previews/manual_abierto.png'));
  });

  testWidgets('Inicio construye lo de abajo solo al desplazarse', skip: !const bool.fromEnvironment('PREVIEWS'),
      (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const Scaffold(body: DashboardScreen())));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('¿Necesitas ampliar o mejorar tu flota?', skipOffstage: false), findsNothing);
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('¿Necesitas ampliar o mejorar tu flota?'), findsOneWidget);
  });

  testWidgets('Pantalla inicio completa', skip: !const bool.fromEnvironment('PREVIEWS'), (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 2000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const Scaffold(body: DashboardScreen())));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await tester.tap(find.text('Tiempo real'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('previews/inicio_completo.png'));
  });

  for (final entry in screens.entries) {
    testWidgets('Pantalla ${entry.key}', skip: !const bool.fromEnvironment('PREVIEWS'),
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      debugDisableShadows = false;
      await tester.pumpWidget(_app(entry.value()));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 500));
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('previews/${entry.key}.png'));
      debugDisableShadows = true;
    });
  }
}
