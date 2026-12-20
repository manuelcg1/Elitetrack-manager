import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:elite_track/documents.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/traccar_api.dart';

Map<String, dynamic> _doc(String placa, String tipo, String situacion, int? dias, {String? vence}) => {
      'documento_id': situacion == 'FALTA' ? null : placa.hashCode ^ tipo.hashCode,
      'vehiculo_id': placa.hashCode,
      'placa': placa,
      'tipo': tipo,
      'tipo_nombre': tipo,
      'vencimiento': vence,
      'situacion': situacion,
      'dias_restantes': dias,
    };

late Future<http.Response> Function(http.Request) _handler;

void main() {
  http.runWithClient(() => TraccarApi.instance, () => MockClient((r) => _handler(r)));

  test('Textos de estado como en el prototipo', () {
    expect(VehicleDoc(_doc('A', 'SOAT', 'VENCIDO', -3, vence: '2026-12-17')).statusText, 'Vencido hace 3 días');
    expect(VehicleDoc(_doc('A', 'SOAT', 'VENCIDO', -3, vence: '2026-12-17')).dateText, 'Venció el 17 dic 2026');
    expect(VehicleDoc(_doc('A', 'SOAT', 'POR_VENCER', 12, vence: '2027-01-01')).statusText, 'Faltan 12 días');
    expect(VehicleDoc(_doc('A', 'SOAT', 'POR_VENCER', 1, vence: '2026-12-21')).statusText, 'Falta 1 día');
    expect(VehicleDoc(_doc('A', 'SOAT', 'POR_VENCER', 0, vence: '2026-12-20')).statusText, 'Vence hoy');
    expect(VehicleDoc(_doc('A', 'Tarjeta', 'VIGENTE', null)).statusText, 'Vigente');
    expect(VehicleDoc(_doc('A', 'Tarjeta', 'VIGENTE', null)).dateText, 'No vence');
    expect(VehicleDoc(_doc('A', 'Póliza', 'FALTA', null)).dateText, 'Sin documento cargado');
  });

  test('Documentos del vehículo por placa, lo más urgente primero', () {
    final docs = [
      _doc('CNJ-129', 'SOAT', 'VIGENTE', 142, vence: '2027-05-11'),
      _doc('CNJ-129', 'Póliza', 'VENCIDO', -3, vence: '2026-12-17'),
      _doc('CNJ-129', 'Revisión técnica', 'POR_VENCER', 12, vence: '2027-01-01'),
      _doc('BKR-512', 'SOAT', 'VENCIDO', -18, vence: '2026-12-02'),
    ].map(VehicleDoc.new).toList();
    final mine = DocumentsStore.forDevice(docs, Device({'id': 1, 'name': 'CNJ 129 Volvo'}));
    expect(mine.map((d) => d.type), ['Póliza', 'Revisión técnica', 'SOAT']);
    expect(DocumentsStore.forDevice(docs, Device({'id': 2, 'name': 'Camión 3'})), isEmpty);
    expect(DocumentsStore.needingAttention(docs), 3);
  });

  test('Lee todas las páginas de la API de Gestión con la sesión', () async {
    final all = [for (var i = 0; i < 130; i++) _doc('P$i', 'SOAT', 'VIGENTE', 100, vence: '2027-03-30')];
    final seen = <String>[];
    _handler = (r) async {
      seen.add('${r.url.path}?${r.url.query}');
      final from = int.parse(r.url.queryParameters['desde']!);
      final limit = int.parse(r.url.queryParameters['limite']!);
      return http.Response(
          jsonEncode({'total': all.length, 'items': all.skip(from).take(limit).toList()}), 200,
          headers: {'content-type': 'application/json'});
    };
    DocumentsStore.instance.clear();
    final docs = await DocumentsStore.instance.load();
    expect(docs, hasLength(130));
    expect(seen, hasLength(2));
    expect(seen.first, startsWith('/gestion/api/documentos?'));
  });

  test('Documentos solo con la pantalla del rol', () {
    void role(List<String> keys) =>
        TraccarApi.instance.user = User({'id': 1, 'administrator': false, 'menuKeys': keys});
    role(['map', 'gestion', 'gestion.documentos']);
    expect(Fleet.instance.canDocuments, isTrue);
    role(['map', 'gestion', 'gestion.inventario']);
    expect(Fleet.instance.canDocuments, isFalse);
    role(['map', 'gestion.documentos']);
    expect(Fleet.instance.canDocuments, isFalse);
    TraccarApi.instance.user = User({'id': 1, 'administrator': true});
    expect(Fleet.instance.canDocuments, isTrue);
  });
}
