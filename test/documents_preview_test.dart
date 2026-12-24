import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/documents.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/documents_screen.dart';
import 'package:elite_track/screens/more_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/document_widgets.dart';

/// Vista previa de Documentos con datos de ejemplo:
///   flutter test test/documents_preview_test.dart --update-goldens --dart-define=PREVIEWS=true
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Inter', ['Inter-Regular.ttf', 'Inter-Medium.ttf', 'Inter-SemiBold.ttf', 'Inter-Bold.ttf']);
  await load('SpaceGrotesk', ['SpaceGrotesk-Medium.ttf', 'SpaceGrotesk-Bold.ttf']);
}

const _types = ['SOAT', 'Revisión técnica', 'Tarjeta de propiedad', 'Póliza vehicular'];
List<Map<String, dynamic>> _sample() {
  final today = DateTime(2026, 12, 20);
  final fleet = {
    'CNJ-129': [142, 12, 'nv', -3], 'BKR-512': [-18, 64, 'nv', 200], 'AXH-334': [25, 180, 'nv', null],
    'C7T-908': [301, 95, 'nv', 160], 'D2M-771': [7, 230, 'nv', 41], 'F4P-260': [88, -40, 'nv', 120],
  };
  return [
    for (final e in fleet.entries)
      for (var i = 0; i < 4; i++)
        () {
          final x = e.value[i];
          final base = {'vehiculo_id': e.key.hashCode, 'placa': e.key, 'tipo': _types[i], 'tipo_nombre': _types[i]};
          if (x == null) return {...base, 'documento_id': null, 'situacion': 'FALTA'};
          if (x == 'nv') return {...base, 'documento_id': 1, 'mime': 'application/pdf', 'situacion': 'VIGENTE'};
          final d = x as int;
          final v = today.add(Duration(days: d));
          return {
            ...base,
            'documento_id': 1, 'mime': i == 0 ? 'image/jpeg' : 'application/pdf',
            'vencimiento': '${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}',
            'dias_restantes': d,
            'situacion': d < 0 ? 'VENCIDO' : d <= 30 ? 'POR_VENCER' : 'VIGENTE',
          };
        }(),
  ];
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
  http.runWithClient(
      () => TraccarApi.instance,
      () => MockClient((r) async => http.Response(
          jsonEncode({'total': 24, 'items': _sample()}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'})));

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });
  setUp(() {
    DocumentsStore.instance.clear();
    TraccarApi.instance.user = User({
      'id': 1, 'name': 'Transportes Andinos', 'email': 'demo@elitetrack.site', 'administrator': false,
      'menuKeys': ['map', 'vehicles', 'reports', 'reports.stops', 'reports.replay', 'gestion', 'gestion.documentos'],
      'attributes': {},
    });
  });

  final screens = <String, Widget Function()>{
    'documentos': () => const DocumentsScreen(),
    'documentos_mas': () => const MoreScreen(),
    'documentos_detalle': () => Scaffold(
        backgroundColor: Brand.bg,
        body: ListView(padding: const EdgeInsets.all(16), children: [
          VehicleDocumentsCard(device: Device({'id': 3, 'name': 'CNJ-129'})),
        ])),
  };
  for (final entry in screens.entries) {
    testWidgets('Pantalla ${entry.key}', skip: !const bool.fromEnvironment('PREVIEWS'), (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(entry.value()));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 500));
      if (entry.key == 'documentos') {
        await tester.tap(find.text('CNJ-129'));
        await tester.pump(const Duration(milliseconds: 500));
      }
      if (entry.key == 'documentos_mas') {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('previews/${entry.key}.png'));
    });
  }
}
