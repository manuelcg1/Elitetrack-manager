import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/io.dart';

import 'package:elite_track/event_format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';

enum VehicleStatus {
  moving('En movimiento', Brand.moving, Brand.movingTint, Brand.greenDark),
  stopped('Detenido', Brand.navy, Brand.soft, Brand.navy),
  offline('Conectando', Brand.offline, Brand.offlineTint, Brand.muted),
  alert('Con alerta', Brand.red, Brand.redTint, Brand.redText);

  final String label;
  final Color color;
  final Color tint;
  final Color text;
  const VehicleStatus(this.label, this.color, this.tint, this.text);
}

enum AlertLevel {
  critical(Brand.red, Brand.redTint, Brand.redText, BrandIcons.signal),
  warning(Brand.amber, Brand.amberTint, Brand.amberText, BrandIcons.speed),
  info(Brand.navy, Brand.soft, Brand.navy, BrandIcons.bell);

  final Color color;
  final Color tint;
  final Color text;
  final BrandIcons icon;
  const AlertLevel(this.color, this.tint, this.text, this.icon);
}

/// Una alerta para mostrar: viene del servidor (evento) o, si el perfil no
/// tiene reportes, del historial de avisos push de este teléfono.
class AlertItem {
  final String title;
  final String type;
  final int? deviceId;
  final String? deviceName;
  final String? detail;
  final DateTime time;
  final int? eventId;
  final AlertLevel level;

  /// Eventos del módulo de Alertas: se abren por su posición.
  final int? positionId;

  AlertItem({
    required this.title,
    required this.type,
    required this.time,
    required this.level,
    this.deviceId,
    this.deviceName,
    this.detail,
    this.eventId,
    this.positionId,
  });

  String get subtitle => deviceName ?? detail ?? '';

  static AlertItem fromEvent(TraccarEvent e, String? deviceName) {
    final title = eventTitle(e).replaceFirst('📡 ', '');
    final type = title.startsWith('Alarma: ') ? title.substring(8) : title;
    return AlertItem(
      title: title,
      type: type,
      deviceId: e.deviceId,
      deviceName: deviceName,
      time: (e.eventTime ?? DateTime.now()).toLocal(),
      eventId: e.id,
      level: levelOf(e),
    );
  }

  /// Evento del módulo de Alertas de la plataforma.
  static AlertItem fromAlertEvent(Map<String, dynamic> e, String? deviceName) {
    final name = (e['alertName'] as String?)?.trim();
    final message = (e['message'] as String?)?.trim();
    final title = (name != null && name.isNotEmpty)
        ? name
        : (message != null && message.isNotEmpty)
            ? message
            : (e['type'] as String? ?? 'Alerta');
    final severity = e['severity'] as String? ?? '';
    final positionId = (e['positionId'] as num?)?.toInt() ?? 0;
    return AlertItem(
      title: title,
      type: title,
      deviceId: (e['deviceId'] as num?)?.toInt(),
      deviceName: deviceName ?? e['deviceName'] as String?,
      detail: message,
      time: (DateTime.tryParse('${e['eventTime']}') ?? DateTime.now()).toLocal(),
      positionId: positionId > 0 ? positionId : null,
      level: switch (severity) {
        'critical' || 'high' => AlertLevel.critical,
        'medium' => AlertLevel.warning,
        _ => AlertLevel.info,
      },
    );
  }

  static AlertItem fromPush(PushRecord r, {String? deviceName}) {
    final title = r.title.replaceFirst('📡 ', '');
    final lower = title.toLowerCase();
    return AlertItem(
      title: title,
      type: title,
      detail: r.body,
      deviceId: r.deviceId,
      deviceName: deviceName,
      time: r.received.toLocal(),
      eventId: r.eventId,
      positionId: r.positionId,
      level: lower.contains('jammer') || lower.contains('sos') || lower.contains('alarma')
          ? AlertLevel.critical
          : lower.contains('velocidad') || lower.contains('geocerca')
              ? AlertLevel.warning
              : AlertLevel.info,
    );
  }

  static AlertLevel levelOf(TraccarEvent e) {
    switch (e.type) {
      case 'alarm':
        final alarm = e.alarm ?? '';
        if (alarm.contains('overspeed') || alarm.contains('geofence')) return AlertLevel.warning;
        return AlertLevel.critical;
      case 'deviceOverspeed':
      case 'geofenceEnter':
      case 'geofenceExit':
      case 'deviceFuelDrop':
      case 'maintenance':
        return AlertLevel.warning;
      default:
        return AlertLevel.info;
    }
  }
}

/// Estado vivo de la flota: vehículos, últimas posiciones (WebSocket
/// /api/socket, el mismo que usa la web) y alertas de hoy.
class Fleet extends ChangeNotifier with WidgetsBindingObserver {
  Fleet._();
  static final Fleet instance = Fleet._();

  final _api = TraccarApi.instance;

  Map<int, Device> devices = {};
  Map<int, Position> positions = {};
  List<AlertItem> todayAlerts = [];
  bool loaded = false;
  bool alertsFromPhone = false;

  /// Geocercas asignadas al usuario y cuáles se muestran en el mapa.
  List<Geofence> geofences = [];
  List<GeofenceFolder> geofenceFolders = [];
  Set<int> shownGeofenceIds = {};

  /// Alertas configuradas en la plataforma: las generales del usuario
  /// ("todos los dispositivos") y las vinculadas a cada vehículo o grupo.
  /// null = aún no cargadas (o no se pudieron cargar): no se filtra.
  List<NotificationRule>? _alwaysRules;

  /// Alertas del módulo de Alertas de la plataforma (null = el usuario no
  /// tiene ese módulo). Si existen, son la fuente de la lista de alertas.
  List<Map<String, dynamic>>? _moduleAlerts;

  /// El servidor tiene la consulta de solo lectura /api/alert-events/assigned
  /// (null = aún no se sabe).
  bool? _assignedEvents;

  /// Las alertas salen del módulo de Alertas de la plataforma.
  bool get usesAlertModule => _assignedEvents == true || _moduleAlerts != null;
  Map<int, List<NotificationRule>> _deviceRules = {};
  DateTime? _rulesLoaded;
  String? error;
  DateTime? lastUpdate;

  bool _running = false;
  IOWebSocketChannel? _socket;
  StreamSubscription? _socketSub;
  Timer? _reconnect;
  Timer? _alertsTimer;
  Timer? _alertReload;
  int _retry = 0;

  bool get canReports => _api.user?.hasMenu('reports') ?? false;

  /// Pantallas de Reportes que el rol tiene marcadas en la plataforma. Un rol
  /// sin pantallas marcadas las tiene todas (el servidor las completa).
  bool _screen(String key) => canReports && (_api.user?.hasMenu('reports.$key') ?? false);
  bool get canRoute => _screen('replay');
  bool get canStops => _screen('stops');
  bool get canSummary => _screen('summary');

  /// Documentos de los vehículos: pantalla Documentos del módulo Gestión.
  bool get canDocuments =>
      (_api.user?.hasMenu('gestion') ?? false) && (_api.user?.hasMenu('gestion.documentos') ?? false);

  List<Device> get sortedDevices => devices.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  VehicleStatus statusOf(Device d) {
    if (d.status != 'online') return VehicleStatus.offline;
    final limit = DateTime.now().subtract(const Duration(minutes: 30));
    if (todayAlerts.any((a) =>
        a.deviceId == d.id && a.level == AlertLevel.critical && a.time.isAfter(limit))) {
      return VehicleStatus.alert;
    }
    return (positions[d.id]?.isMoving ?? false) ? VehicleStatus.moving : VehicleStatus.stopped;
  }

  int count(VehicleStatus s) => devices.values.where((d) => statusOf(d) == s).length;

  List<AlertItem> alertsFor(int deviceId) =>
      todayAlerts.where((a) => a.deviceId == deviceId).toList();

  Future<void> start() async {
    if (_running) return;
    _running = true;
    WidgetsBinding.instance.addObserver(this);
    PushService.instance.received.addListener(_onPush);
    await PushHistory.useFor(_api.user?.id ?? 0);
    await refresh();
    _connect();
    _alertsTimer = Timer.periodic(const Duration(minutes: 2), (_) => loadAlerts());
  }

  void stop() {
    _running = false;
    WidgetsBinding.instance.removeObserver(this);
    PushService.instance.received.removeListener(_onPush);
    _alertsTimer?.cancel();
    _alertReload?.cancel();
    _reconnect?.cancel();
    _socketSub?.cancel();
    _socket?.sink.close();
    _socket = null;
    devices = {};
    positions = {};
    todayAlerts = [];
    geofences = [];
    geofenceFolders = [];
    _alwaysRules = null;
    _moduleAlerts = null;
    _assignedEvents = null;
    _deviceRules = {};
    _rulesLoaded = null;
    loaded = false;
  }

  /// Un aviso nuevo: se recarga ya y otra vez a los pocos segundos, por si el
  /// servidor aún no había guardado el evento.
  void _onPush() {
    loadAlerts();
    _alertReload?.cancel();
    _alertReload = Timer(const Duration(seconds: 5), loadAlerts);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _running) {
      refresh();
      if (_socket == null) _connect();
    }
  }

  Future<void> refresh() async {
    try {
      final results = await Future.wait([_api.devices(), _api.latestPositions()]);
      devices = {for (final d in results[0] as List<Device>) d.id: d};
      positions = {for (final p in results[1] as List<Position>) p.deviceId: p};
      error = null;
      lastUpdate = DateTime.now();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Sin conexión con el servidor';
    }
    await Future.wait([_loadRules(), _loadGeofences()]);
    await loadAlerts(notify: false);
    loaded = true;
    notifyListeners();
  }

  // ── Alertas configuradas ──────────────────────────────

  /// Hay una lista de tipos configurados que mostrar.
  bool get rulesLoaded => _moduleAlerts != null || (!usesAlertModule && _alwaysRules != null);

  List<NotificationRule> rulesFor(int deviceId) =>
      [...?_alwaysRules, ...?_deviceRules[deviceId]];

  /// true si el evento corresponde a una alerta configurada para su vehículo.
  bool isConfigured(TraccarEvent e) =>
      _alwaysRules != null && rulesFor(e.deviceId).any((r) => r.matches(e));

  /// Nombres de los tipos configurados (para el vehículo o para todos).
  List<String> configuredTypes({int? deviceId}) {
    final module = _moduleAlerts;
    if (module != null) {
      final group = deviceId == null ? 0 : (devices[deviceId]?.groupId ?? 0);
      List<int> ids(Object? v) => ((v as List?) ?? []).map((e) => (e as num).toInt()).toList();
      return module
          .where((a) => a['active'] != false)
          .where((a) {
            if (deviceId == null) return true;
            final d = ids(a['deviceIds']);
            final g = ids(a['groupIds']);
            if (d.isEmpty && g.isEmpty) return true;
            return d.contains(deviceId) || (group > 0 && g.contains(group));
          })
          .map((a) => '${a['name'] ?? a['type'] ?? 'Alerta'}'.trim())
          .toSet()
          .toList()
        ..sort();
    }
    final rules = deviceId != null
        ? rulesFor(deviceId)
        : [...?_alwaysRules, for (final list in _deviceRules.values) ...list];
    final names = <String>{};
    for (final r in rules) {
      names.addAll(ruleNames(r));
    }
    return names.toList()..sort();
  }

  Future<void> _loadRules() async {
    if (_rulesLoaded != null &&
        DateTime.now().difference(_rulesLoaded!) < const Duration(minutes: 30)) {
      return;
    }
    if (_api.user?.hasMenu('alerts') ?? false) {
      try {
        _moduleAlerts = await _api.alertConfigs();
        _rulesLoaded = DateTime.now();
        return;
      } catch (_) {
        _moduleAlerts = null;
      }
    }
    try {
      final all = await _api.notificationRules();
      final always = all.where((r) => r.always).toList();
      final linked = all.where((r) => !r.always).toList();
      final perDevice = <int, List<NotificationRule>>{};
      if (linked.isNotEmpty) {
        final groupRules = <int, List<NotificationRule>>{};
        final groups = devices.values.map((d) => d.groupId).where((g) => g > 0).toSet();
        Future<void> batch<T>(Iterable<T> items, Future<void> Function(T) task) async {
          final list = items.toList();
          for (var i = 0; i < list.length; i += 6) {
            await Future.wait(list.skip(i).take(6).map(task));
          }
        }

        await batch<int>(groups, (g) async {
          groupRules[g] = await _api.notificationRules(groupId: g);
        });
        await batch<Device>(devices.values, (d) async {
          perDevice[d.id] = [
            ...await _api.notificationRules(deviceId: d.id),
            ...?groupRules[d.groupId],
          ];
        });
      }
      _alwaysRules = always;
      _deviceRules = perDevice;
      _rulesLoaded = DateTime.now();
    } catch (_) {
      // Sin la lista de alertas configuradas no se filtra.
    }
  }

  // ── Geocercas ─────────────────────────────────────────

  static const _geoShownKey = 'geofences_shown';

  Future<void> _loadGeofences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      shownGeofenceIds =
          (prefs.getStringList(_geoShownKey) ?? []).map(int.tryParse).whereType<int>().toSet();
      final (folders, list) = await _api.geofences();
      geofenceFolders = folders;
      geofences = list.where((g) => g.kind != 'unknown').toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final ids = geofences.map((g) => g.id).toSet();
      shownGeofenceIds = shownGeofenceIds.where(ids.contains).toSet();
    } catch (_) {
      // Sin acceso a geocercas: el botón no aparece.
    }
  }

  List<Geofence> get shownGeofences =>
      geofences.where((g) => shownGeofenceIds.contains(g.id)).toList();

  /// Muestra u oculta solo las geocercas indicadas.
  Future<void> setGeofencesShown(Iterable<int> ids, bool shown) async {
    final next = {...shownGeofenceIds};
    if (shown) {
      next.addAll(ids);
    } else {
      next.removeAll(ids);
    }
    shownGeofenceIds = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_geoShownKey, shownGeofenceIds.map((e) => '$e').toList());
  }

  Future<void> loadAlerts({bool notify = true}) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    try {
      todayAlerts = await alertsBetween(start, now);
    } catch (_) {
      // se conserva la lista anterior
    }
    if (notify) notifyListeners();
  }

  /// Alertas de un período. Solo las de alertas configuradas en la plataforma:
  /// 1) eventos del módulo de Alertas si el perfil lo tiene; 2) eventos del
  /// servidor que coinciden con sus notificaciones; 3) avisos recibidos en el
  /// teléfono por este usuario.
  Future<List<AlertItem>> alertsBetween(DateTime from, DateTime to, {int? deviceId}) async {
    if (_assignedEvents != false) {
      try {
        final events = await _api.alertEvents(from, to, deviceId: deviceId, assigned: true);
        _assignedEvents = true;
        alertsFromPhone = false;
        return events.map((e) {
          final id = (e['deviceId'] as num?)?.toInt();
          return AlertItem.fromAlertEvent(e, devices[id]?.name);
        }).toList()
          ..sort((a, b) => b.time.compareTo(a.time));
      } on ApiException catch (e) {
        // Servidor sin la consulta de solo lectura: se usa la del módulo.
        if (e.statusCode == 404 || e.statusCode == 405) {
          _assignedEvents = false;
        } else if (!e.forbidden) {
          rethrow;
        }
      } catch (_) {
        // sin conexión
      }
    }
    if (_assignedEvents != true && _moduleAlerts != null) {
      try {
        final events = await _api.alertEvents(from, to, deviceId: deviceId);
        alertsFromPhone = false;
        return events.map((e) {
          final id = (e['deviceId'] as num?)?.toInt();
          return AlertItem.fromAlertEvent(e, devices[id]?.name);
        }).toList()
          ..sort((a, b) => b.time.compareTo(a.time));
      } on ApiException catch (e) {
        if (!e.forbidden) rethrow;
      } catch (_) {
        // sin conexión: se usan los avisos del teléfono
      }
    } else if (canReports && (_alwaysRules != null)) {
      try {
        final events = await _api.eventsBetween(from, to, deviceId: deviceId);
        alertsFromPhone = false;
        final items = events
            .where(isConfigured)
            .map((e) => AlertItem.fromEvent(e, devices[e.deviceId]?.name))
            .toList();
        if (deviceId != null) return items;
        // Los avisos del módulo de Alertas no son eventos de Traccar: se suman
        // los recibidos en el teléfono por este usuario.
        final ids = items.map((i) => i.eventId).whereType<int>().toSet();
        final pushes = await _phoneAlerts(from, to);
        return [...items, ...pushes.where((p) => p.eventId == null || !ids.contains(p.eventId))]
          ..sort((a, b) => b.time.compareTo(a.time));
      } on ApiException catch (e) {
        if (!e.forbidden) rethrow;
      } catch (_) {
        // sin conexión: se usan los avisos del teléfono
      }
    }
    alertsFromPhone = true;
    if (deviceId != null) return [];
    return _phoneAlerts(from, to);
  }

  Future<List<AlertItem>> _phoneAlerts(DateTime from, DateTime to) async {
    final history = await PushHistory.load();
    return history
        .where((r) => r.received.isAfter(from) && r.received.isBefore(to.add(const Duration(minutes: 1))))
        .map(AlertItem.fromPush)
        .toList()
      ..sort((a, b) => b.time.compareTo(a.time));
  }

  // ── WebSocket ─────────────────────────────────────────

  void _connect() {
    final cookie = _api.sessionCookie;
    if (!_running || cookie == null) return;
    try {
      final channel = IOWebSocketChannel.connect(
        _api.socketUri,
        headers: {'Cookie': cookie},
        pingInterval: const Duration(seconds: 30),
      );
      _socket = channel;
      _socketSub = channel.stream.listen(
        _onSocket,
        onDone: _scheduleReconnect,
        onError: (Object e) async {
          if (e is WebSocketException || e is HttpException) {
            await _api.restoreSession().catchError((_) => null);
          }
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _socketSub?.cancel();
    _socket = null;
    if (!_running) return;
    _retry = (_retry + 1).clamp(1, 6);
    _reconnect?.cancel();
    _reconnect = Timer(Duration(seconds: 5 * _retry), () {
      refresh();
      _connect();
    });
  }

  void _onSocket(dynamic message) {
    _retry = 0;
    Map<String, dynamic> data;
    try {
      data = jsonDecode(message as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    var changed = false;
    for (final d in (data['devices'] as List?) ?? const []) {
      final device = Device(d as Map<String, dynamic>);
      if (device.disabled) continue;
      devices[device.id] = device;
      changed = true;
    }
    for (final p in (data['positions'] as List?) ?? const []) {
      final position = Position(p as Map<String, dynamic>);
      positions[position.deviceId] = position;
      changed = true;
    }
    final events = (data['events'] as List?) ?? const [];
    if (events.isNotEmpty && usesAlertModule) {
      _alertReload?.cancel();
      _alertReload = Timer(const Duration(seconds: 3), loadAlerts);
    } else if (events.isNotEmpty && canReports && _alwaysRules != null) {
      for (final e in events) {
        final event = TraccarEvent(e as Map<String, dynamic>);
        if (!isConfigured(event)) continue;
        if (todayAlerts.any((a) => a.eventId == event.id)) continue;
        todayAlerts.insert(0, AlertItem.fromEvent(event, devices[event.deviceId]?.name));
      }
      changed = true;
    }
    if (changed) {
      lastUpdate = DateTime.now();
      notifyListeners();
    }
  }
}

/// Paradas calculadas en la app (cuando el perfil no tiene reportes):
/// tramos de al menos [minimum] con el vehículo quieto.
List<Stop> computeStops(List<Position> route, {Duration minimum = const Duration(minutes: 5)}) {
  final stops = <Stop>[];
  Position? start;
  Position? last;
  void close() {
    final first = start, end = last;
    if (first != null && end != null) {
      final s = first.fixTime, e = end.fixTime;
      if (s != null && e != null && e.difference(s) >= minimum) {
        stops.add(Stop(s, e, first.latitude, first.longitude, first.address));
      }
    }
    start = null;
  }

  for (final p in route) {
    final still = p.speedKmh < 2 && p.motion != true;
    if (still) {
      start ??= p;
      last = p;
    } else {
      close();
    }
  }
  close();
  return stops;
}

/// Tiempo en movimiento de un recorrido.
Duration movingTime(List<Position> route) {
  var total = Duration.zero;
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1].fixTime, b = route[i].fixTime;
    if (a == null || b == null) continue;
    if (route[i].speedKmh > 3 || route[i - 1].speedKmh > 3) {
      final step = b.difference(a);
      if (step < const Duration(minutes: 10)) total += step;
    }
  }
  return total;
}
