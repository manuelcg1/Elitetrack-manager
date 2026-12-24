import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'package:elite_track/models.dart';
import 'package:elite_track/traccar_api.dart';

/// Situación de un documento, con los mismos nombres y colores de la web
/// (Gestión › Documentos).
enum DocStatus {
  vencido('Vencido', Color(0xFF991B1B), Color(0xFFFEE2E2)),
  porVencer('Por vencer', Color(0xFF9A3412), Color(0xFFFFEDD5)),
  falta('Falta cargar', Color(0xFF334155), Color(0xFFE8EDF2)),
  vigente('Vigente', Color(0xFF166534), Color(0xFFDCFCE7)),
  otro('Sin estado', Color(0xFF475569), Color(0xFFF1F5F9));

  final String label;
  final Color color;
  final Color background;
  const DocStatus(this.label, this.color, this.background);

  static DocStatus parse(String? value) => switch (value) {
        'VENCIDO' => vencido,
        'POR_VENCER' => porVencer,
        'FALTA' => falta,
        'VIGENTE' => vigente,
        _ => otro,
      };
}

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'set', 'oct', 'nov', 'dic'];

String docDate(DateTime d) => '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

/// Un documento de un vehículo, o el aviso de que falta cargarlo.
class VehicleDoc {
  final Map<String, dynamic> json;
  VehicleDoc(this.json);

  int? get documentId => (json['documento_id'] as num?)?.toInt();
  int? get vehicleId => (json['vehiculo_id'] as num?)?.toInt();
  String get plate => (json['placa'] as String?) ?? '';
  String get type => (json['tipo_nombre'] as String?) ?? (json['tipo'] as String?) ?? 'Documento';
  DateTime? get expires => DateTime.tryParse((json['vencimiento'] as String?) ?? '');
  int? get daysLeft => (json['dias_restantes'] as num?)?.toInt();
  DocStatus get status => DocStatus.parse(json['situacion'] as String?);
  String? get number => json['numero'] as String?;
  String get mime => (json['mime'] as String?) ?? 'application/pdf';
  bool get hasFile => documentId != null;
  bool get isPdf => mime == 'application/pdf';

  /// PDF, PNG, WEBP o JPG, como en la web.
  String get extension => switch (mime) {
        'application/pdf' => 'PDF',
        'image/png' => 'PNG',
        'image/webp' => 'WEBP',
        _ => 'JPG',
      };

  /// Nombre al guardar o compartir: «CNJ-129 Revisión técnica.pdf».
  String get fileName => '$plate $type.${extension.toLowerCase()}'
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-');

  /// Texto del estado: cuántos días faltan o hace cuánto venció.
  String get statusText {
    final d = daysLeft;
    switch (status) {
      case DocStatus.vencido:
        if (d == null) return 'Vencido';
        if (d == 0) return 'Vence hoy';
        return d == -1 ? 'Vencido hace 1 día' : 'Vencido hace ${-d} días';
      case DocStatus.porVencer:
      case DocStatus.vigente:
        if (expires == null || d == null) return status.label;
        if (d == 0) return 'Vence hoy';
        return d == 1 ? 'Falta 1 día' : 'Faltan $d días';
      default:
        return status.label;
    }
  }

  /// Línea con la fecha: «Vence el 02 may 2027», «No vence» o «Sin documento cargado».
  String get dateText {
    if (status == DocStatus.falta) return 'Sin documento cargado';
    final e = expires;
    if (e == null) return 'No vence';
    return status == DocStatus.vencido && (daysLeft ?? 0) < 0
        ? 'Venció el ${docDate(e)}'
        : 'Vence el ${docDate(e)}';
  }
}

/// Placa sin guiones ni espacios, en mayúsculas, para comparar con el nombre
/// del dispositivo de Traccar.
String plateKey(String text) => text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// Documentos de los vehículos del usuario, leídos de la API de Gestión
/// (/gestion/api) con la misma sesión de Traccar. La API ya devuelve solo las
/// placas del usuario.
class DocumentsStore {
  DocumentsStore._();
  static final DocumentsStore instance = DocumentsStore._();

  static const _page = 100;
  static const _maxAge = Duration(minutes: 5);

  Future<List<VehicleDoc>>? _loading;
  DateTime? _loadedAt;

  Future<List<VehicleDoc>> load({bool force = false}) {
    final fresh = _loadedAt != null && DateTime.now().difference(_loadedAt!) < _maxAge;
    if (force || _loading == null || !fresh) {
      _loadedAt = DateTime.now();
      _loading = _fetch().catchError((Object e) {
        _loading = null;
        _loadedAt = null;
        throw e;
      });
    }
    return _loading!;
  }

  void clear() {
    _loading = null;
    _loadedAt = null;
    _deleteFiles();
  }

  /// Copia local de los archivos ya abiertos (se borra al cerrar sesión). El id
  /// cambia con cada versión del documento, así que la copia no queda vieja.
  static Future<Directory> filesDir() async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/documentos');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _deleteFiles() async {
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/documentos');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  /// El archivo del documento: lo baja la primera vez y luego usa la copia.
  Future<File> file(VehicleDoc doc, {void Function(double)? onProgress}) async {
    final target = File('${(await filesDir()).path}/${doc.documentId}.${doc.extension.toLowerCase()}');
    if (await target.exists() && await target.length() > 0) return target;
    await TraccarApi.instance.downloadDocument(doc.documentId!, target, onProgress: onProgress);
    return target;
  }

  Future<List<VehicleDoc>> _fetch() async {
    final docs = <VehicleDoc>[];
    for (var from = 0;; from += _page) {
      final data = await TraccarApi.instance.documents(from: from, limit: _page);
      final items = (data['items'] as List? ?? const []).cast<Map<String, dynamic>>();
      docs.addAll(items.map(VehicleDoc.new));
      final total = (data['total'] as num?)?.toInt() ?? 0;
      if (items.length < _page || docs.length >= total) break;
    }
    return docs;
  }

  /// Documentos de un dispositivo: su nombre debe ser la placa o contenerla.
  static List<VehicleDoc> forDevice(List<VehicleDoc> docs, Device device) {
    final name = plateKey(device.name);
    final exact = docs.where((d) => plateKey(d.plate) == name).toList();
    if (exact.isNotEmpty) return sortDocs(exact);
    return sortDocs(docs.where((d) {
      final key = plateKey(d.plate);
      return key.length >= 5 && name.contains(key);
    }).toList());
  }

  /// Agrupa por placa.
  static Map<String, List<VehicleDoc>> byPlate(List<VehicleDoc> docs) {
    final map = <String, List<VehicleDoc>>{};
    for (final d in docs) {
      map.putIfAbsent(d.plate, () => []).add(d);
    }
    return map.map((k, v) => MapEntry(k, sortDocs(v)));
  }

  static List<VehicleDoc> sortDocs(List<VehicleDoc> docs) => docs
    ..sort((a, b) {
      final s = a.status.index.compareTo(b.status.index);
      if (s != 0) return s;
      return (a.daysLeft ?? 1 << 30).compareTo(b.daysLeft ?? 1 << 30);
    });

  /// Cuántos están vencidos o por vencer.
  static int needingAttention(List<VehicleDoc> docs) => docs
      .where((d) => d.status == DocStatus.vencido || d.status == DocStatus.porVencer)
      .length;
}
