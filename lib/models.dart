/// Modelos mínimos de la API REST de Traccar que usa la app.
class User {
  final Map<String, dynamic> json;
  User(this.json);

  int get id => json['id'] as int;
  String get name => (json['name'] as String?) ?? '';
  String get email => (json['email'] as String?) ?? '';
  bool get administrator => json['administrator'] == true;
  bool get readonly => json['readonly'] == true;
  int get roleId => (json['roleId'] as num?)?.toInt() ?? 0;
  Map<String, dynamic> get attributes =>
      Map<String, dynamic>.from((json['attributes'] as Map?) ?? {});

  /// Igual que useMenuAccess de la web: si el servidor no envía menuKeys,
  /// decide el flag de administrador.
  bool hasMenu(String key) {
    if (administrator) return true;
    final keys = json['menuKeys'];
    if (keys is List) return keys.contains(key);
    return administrator;
  }

  /// "Administración" (la plataforma web dentro de la app) solo para
  /// administradores.
  bool get canAdminister => administrator;

  bool get canSeeVehicles => hasMenu('map') || hasMenu('vehicles');

  List<String> get notificationTokens {
    final value = attributes['notificationTokens'];
    if (value is! String || value.trim().isEmpty) return [];
    return value
        .split(RegExp(r'[, ]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
}

class Device {
  final Map<String, dynamic> json;
  Device(this.json);

  int get id => json['id'] as int;
  String get name => (json['name'] as String?) ?? 'Dispositivo $id';
  String get status => (json['status'] as String?) ?? 'unknown';
  bool get disabled => json['disabled'] == true;
  DateTime? get lastUpdate => DateTime.tryParse(json['lastUpdate'] ?? '');
  int? get positionId => (json['positionId'] as num?)?.toInt();
}

class TraccarEvent {
  final Map<String, dynamic> json;
  TraccarEvent(this.json);

  int get id => json['id'] as int;
  String get type => (json['type'] as String?) ?? '';
  int get deviceId => (json['deviceId'] as num?)?.toInt() ?? 0;
  int get positionId => (json['positionId'] as num?)?.toInt() ?? 0;
  DateTime? get eventTime => DateTime.tryParse(json['eventTime'] ?? '');
  Map<String, dynamic> get attributes =>
      Map<String, dynamic>.from((json['attributes'] as Map?) ?? {});
  String? get alarm => attributes['alarm'] as String?;
}

extension DeviceExtra on Device {
  String get uniqueId => (json['uniqueId'] as String?) ?? '';
  String? get model => _text(json['model']);
  String? get category => _text(json['category']);
  String? get phone => _text(json['phone']);
  String? get contact => _text(json['contact']);

  /// Texto secundario: placa/modelo si existe, si no el identificador.
  String get subtitle => model ?? contact ?? uniqueId;
}

String? _text(dynamic value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

class Position {
  final Map<String, dynamic> json;
  Position(this.json);

  int get id => (json['id'] as num?)?.toInt() ?? 0;
  int get deviceId => (json['deviceId'] as num?)?.toInt() ?? 0;
  double get latitude => (json['latitude'] as num?)?.toDouble() ?? 0;
  double get longitude => (json['longitude'] as num?)?.toDouble() ?? 0;
  /// Tiene coordenadas. Se muestra en el mapa aunque el GPS no haya fijado
  /// la ubicación: entonces es la última conocida (así lo hace la web).
  bool get hasLocation => latitude != 0 || longitude != 0;

  /// El GPS fijó la ubicación al enviarla (Traccar: valid).
  bool get gpsFix => json['valid'] != false;

  /// Ubicación fijada por el GPS: la que sirve para trazar recorridos.
  bool get valid => gpsFix && hasLocation;

  /// Traccar guarda la velocidad en nudos.
  double get speedKnots => (json['speed'] as num?)?.toDouble() ?? 0;
  double get speedKmh => speedKnots * 1.852;
  double get course => (json['course'] as num?)?.toDouble() ?? 0;
  DateTime? get fixTime => DateTime.tryParse(json['fixTime'] ?? '')?.toLocal();
  DateTime? get deviceTime => DateTime.tryParse(json['deviceTime'] ?? '')?.toLocal();
  String? get address => _text(json['address']);
  Map<String, dynamic> get attributes =>
      Map<String, dynamic>.from((json['attributes'] as Map?) ?? {});
  bool? get ignition => attributes['ignition'] as bool?;
  bool? get motion => attributes['motion'] as bool?;
  double? get totalDistance => (attributes['totalDistance'] as num?)?.toDouble();

  bool get isMoving => motion ?? (speedKmh > 3);

  String get coordinates =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
  String get place => address ?? coordinates;
}

/// Parada de /api/reports/stops o calculada en la app.
class Stop {
  final DateTime start;
  final DateTime end;
  final double latitude;
  final double longitude;
  final String? address;

  Stop(this.start, this.end, this.latitude, this.longitude, this.address);

  Duration get duration => end.difference(start);

  factory Stop.fromJson(Map<String, dynamic> json) => Stop(
        DateTime.parse(json['startTime']).toLocal(),
        DateTime.parse(json['endTime']).toLocal(),
        (json['latitude'] as num?)?.toDouble() ?? 0,
        (json['longitude'] as num?)?.toDouble() ?? 0,
        _text(json['address']),
      );
}

extension DeviceGroup on Device {
  int get groupId => (json['groupId'] as num?)?.toInt() ?? 0;
}

/// Geocerca de Traccar. El área viene en WKT con "latitud longitud":
/// CIRCLE (lat lon, radio), POLYGON ((lat lon, ...)) o LINESTRING (lat lon, ...).
class Geofence {
  final Map<String, dynamic> json;
  Geofence(this.json);

  int get id => (json['id'] as num?)?.toInt() ?? 0;
  String get name => (json['name'] as String?) ?? 'Geocerca $id';
  String get area => (json['area'] as String?) ?? '';
  Map<String, dynamic> get attributes =>
      Map<String, dynamic>.from((json['attributes'] as Map?) ?? {});
  String? get color => _text(attributes['color']);

  /// Carpeta (grupo de geocercas) en la plataforma; 0 = sin carpeta.
  int get folderId => int.tryParse('${json['folderId'] ?? attributes['folderId'] ?? 0}') ?? 0;

  String get kind {
    final a = area.trimLeft().toUpperCase();
    if (a.startsWith('CIRCLE')) return 'circle';
    if (a.startsWith('POLYGON')) return 'polygon';
    if (a.startsWith('LINESTRING')) return 'line';
    return 'unknown';
  }

  /// Pares (lat, lon) del área; en un círculo, el centro.
  List<(double, double)> get points {
    final numbers = RegExp(r'-?\d+(?:\.\d+)?(?:[eE]-?\d+)?')
        .allMatches(area)
        .map((m) => double.parse(m.group(0)!))
        .toList();
    final pairs = <(double, double)>[];
    final count = kind == 'circle' ? 2 : numbers.length - numbers.length % 2;
    for (var i = 0; i + 1 < count; i += 2) {
      pairs.add((numbers[i], numbers[i + 1]));
    }
    return pairs;
  }

  /// Radio en metros (solo círculos).
  double get radius {
    if (kind != 'circle') return 0;
    final match = RegExp(r',\s*(-?\d+(?:\.\d+)?)\s*\)').firstMatch(area);
    return double.tryParse(match?.group(1) ?? '') ?? 0;
  }
}

/// Carpeta de geocercas (grupo) de la plataforma.
class GeofenceFolder {
  final int id;
  final String name;
  final int parentId;
  GeofenceFolder(this.id, this.name, this.parentId);

  factory GeofenceFolder.fromJson(Map<String, dynamic> json) => GeofenceFolder(
        (json['id'] as num?)?.toInt() ?? 0,
        (json['name'] as String?) ?? 'Carpeta',
        (json['parentid'] as num?)?.toInt() ?? 0,
      );
}

/// Comando guardado en la plataforma (por ejemplo, corte de motor).
class SavedCommand {
  final Map<String, dynamic> json;
  SavedCommand(this.json);

  int get id => (json['id'] as num?)?.toInt() ?? 0;
  String get type => (json['type'] as String?) ?? '';
  String get description => (json['description'] as String?) ?? type;

  String get _text => '$type ${json['description'] ?? ''}'.toLowerCase();

  bool get isEngineResume =>
      type == 'engineResume' ||
      RegExp(r'restable|reanud|desbloq|reactiv|encender').hasMatch(_text);

  bool get isEngineStop =>
      !isEngineResume &&
      (type == 'engineStop' || RegExp(r'apag|corte|cortar|bloque|detener motor').hasMatch(_text));
}

/// Alerta configurada en la plataforma (notificación de Traccar).
class NotificationRule {
  final Map<String, dynamic> json;
  NotificationRule(this.json);

  int get id => (json['id'] as num?)?.toInt() ?? 0;
  String get type => (json['type'] as String?) ?? '';
  bool get always => json['always'] == true;
  Map<String, dynamic> get attributes =>
      Map<String, dynamic>.from((json['attributes'] as Map?) ?? {});

  /// Tipos de alarma elegidos; vacío = todas las alarmas.
  Set<String> get alarms => ((attributes['alarms'] as String?) ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet();

  bool matches(TraccarEvent event) {
    if (event.type != type) return false;
    if (type != 'alarm' || alarms.isEmpty) return true;
    final eventAlarms = (event.alarm ?? '').split(',').map((e) => e.trim());
    return eventAlarms.any(alarms.contains);
  }
}
