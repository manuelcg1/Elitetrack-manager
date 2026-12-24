import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/documents.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/dashboard_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';

/// Documentos no debe costar nada al abrir la app: ni la lista ni los archivos
/// se piden hasta entrar a Más o al detalle de un vehículo.
void main() {
  final requests = <Uri>[];
  final tmp = Directory.systemTemp.createTempSync('docs');
  http.runWithClient(
      () => TraccarApi.instance,
      () => MockClient((r) async {
            requests.add(r.url);
            if (r.url.path.contains('/gestion/api/documentos/') && r.url.path.endsWith('/archivo')) {
              return http.Response.bytes(List.filled(5000, 7), 200,
                  headers: {'content-type': 'application/pdf', 'content-length': '5000'});
            }
            return http.Response(r.url.path.contains('gestion') ? '{"total":0,"items":[]}' : '[]', 200,
                headers: {'content-type': 'application/json'});
          }));

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tmp.path);
  });

  testWidgets('Al abrir la app (Inicio) no se consulta Documentos', (tester) async {
    TraccarApi.instance.user = User({
      'id': 1, 'name': 'Prueba', 'administrator': false,
      'menuKeys': ['map', 'vehicles', 'gestion', 'gestion.documentos'], 'attributes': {},
    });
    await tester.pumpWidget(MaterialApp(theme: Brand.theme(), home: const Scaffold(body: DashboardScreen())));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
    expect(requests.where((u) => u.path.contains('gestion')), isEmpty);
  });

  test('El archivo se baja una vez y luego se usa la copia', () async {
    final doc = VehicleDoc({'documento_id': 42, 'placa': 'CNJ-129', 'tipo_nombre': 'SOAT', 'mime': 'application/pdf', 'situacion': 'VIGENTE'});
    requests.clear();
    final progress = <double>[];
    final file = await DocumentsStore.instance.file(doc, onProgress: progress.add);
    expect(await file.length(), 5000);
    expect(progress.last, 1.0);
    await DocumentsStore.instance.file(doc);
    expect(requests.where((u) => u.path.endsWith('/gestion/api/documentos/42/archivo')), hasLength(1));
    expect(doc.fileName, 'CNJ-129 SOAT.pdf');
  });
}
