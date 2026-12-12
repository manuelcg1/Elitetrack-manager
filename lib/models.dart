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
    final keys = json['menuKeys'];
    if (keys is List) return keys.contains(key);
    return administrator;
  }

  /// Secciones de la web que se abren en "Administración".
  static const adminMenuKeys = [
    'settings',
    'geofences',
    'reports',
    'roles',
    'monitoring',
  ];

  bool get canAdminister =>
      administrator || adminMenuKeys.any((key) => hasMenu(key));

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
  bool get valid => json['valid'] != false && (latitude != 0 || longitude != 0);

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
