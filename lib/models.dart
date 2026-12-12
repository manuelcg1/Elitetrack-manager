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
