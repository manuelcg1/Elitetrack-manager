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
  offline('Sin señal', Brand.offline, Brand.offlineTint, Brand.muted),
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

  AlertItem({
    required this.title,
    required this.type,
    required this.time,
    required this.level,
    this.deviceId,
    this.deviceName,
    this.detail,
    this.eventId,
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

  static AlertItem fromPush(PushRecord r) {
    final title = r.title.replaceFirst('📡 ', '');
    final lower = title.toLowerCase();
    return AlertItem(
      title: title,
      type: title,
      detail: r.body,
      time: r.received.toLocal(),
      eventId: r.eventId,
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
  bool geofencesVisible = true;
  Set<int> hiddenGeofences = {};

  /// Alertas configuradas en la plataforma: las generales del usuario
  /// ("todos los dispositivos") y las vinculadas a cada vehículo o grupo.
  /// null = aún no cargadas (o no se pudieron cargar): no se filtra.
  List<NotificationRule>? _alwaysRules;
  Map<int, List<NotificationRule>> _deviceRules = {};
  DateTime? _rulesLoaded;
  String? error;
  DateTime? lastUpdate;

  bool _running = false;
  IOWebSocketChannel? _socket;
  StreamSubscription? _socketSub;
  Timer? _reconnect;
  Timer? _alertsTimer;
  int _retry = 0;

  bool get canReports => _api.user?.hasMenu('reports') ?? false;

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
    await refresh();
    _connect();
    _alertsTimer = Timer.periodic(const Duration(minutes: 2), (_) => loadAlerts());
  }

  void stop() {
    _running = false;
    WidgetsBinding.instance.removeObserver(this);
    PushService.instance.received.removeListener(_onPush);
    _alertsTimer?.cancel();
    _reconnect?.cancel();
    _socketSub?.cancel();
    _socket?.sink.close();
    _socket = null;
    devices = {};
    positions = {};
    todayAlerts = [];
    geofences = [];
    _alwaysRules = null;
    _deviceRules = {};
    _rulesLoaded = null;
    loaded = false;
  }

  void _onPush() => loadAlerts();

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

  bool get rulesLoaded => _alwaysRules != null;

  List<NotificationRule> rulesFor(int deviceId) =>
      [...?_alwaysRules, ...?_deviceRules[deviceId]];

  /// true si el evento corresponde a una alerta configurada para su vehículo.
  bool isConfigured(TraccarEvent e) =>
      !rulesLoaded || rulesFor(e.deviceId).any((r) => r.matches(e));

  /// Nombres de los tipos configurados (para el vehículo o para todos).
  List<String> configuredTypes({int? deviceId}) {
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

  static const _geoVisibleKey = 'geofences_visible';
  static const _geoHiddenKey = 'geofences_hidden';

  Future<void> _loadGeofences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      geofencesVisible = prefs.getBool(_geoVisibleKey) ?? true;
      hiddenGeofences =
          (prefs.getStringList(_geoHiddenKey) ?? []).map(int.parse).toSet();
      geofences = (await _api.geofences()).where((g) => g.kind != 'unknown').toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } catch (_) {
      // Sin acceso a geocercas: el botón no aparece.
    }
  }

  List<Geofence> get shownGeofences => geofencesVisible
      ? geofences.where((g) => !hiddenGeofences.contains(g.id)).toList()
      : [];

  Future<void> setGeofencesVisible(bool visible) async {
    geofencesVisible = visible;
    if (visible && hiddenGeofences.length == geofences.length) hiddenGeofences = {};
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_geoVisibleKey, visible);
    await prefs.setStringList(_geoHiddenKey, hiddenGeofences.map((e) => '$e').toList());
  }

  Future<void> setGeofenceShown(int id, bool shown) async {
    if (shown) {
      hiddenGeofences.remove(id);
      geofencesVisible = true;
    } else {
      hiddenGeofences.add(id);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_geoVisibleKey, geofencesVisible);
    await prefs.setStringList(_geoHiddenKey, hiddenGeofences.map((e) => '$e').toList());
  }

  Future<void> loadAlerts({bool notify = true}) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    todayAlerts = await alertsBetween(start, now);
    if (notify) notifyListeners();
  }

  /// Alertas de un período: del servidor si el perfil tiene reportes,
  /// si no, de los avisos recibidos en el teléfono.
  Future<List<AlertItem>> alertsBetween(DateTime from, DateTime to, {int? deviceId}) async {
    if (canReports) {
      try {
        final events = await _api.eventsBetween(from, to, deviceId: deviceId);
        alertsFromPhone = false;
        return events
            .where(isConfigured)
            .map((e) => AlertItem.fromEvent(e, devices[e.deviceId]?.name))
            .toList();
      } on ApiException catch (e) {
        if (!e.forbidden) rethrow;
      } catch (_) {
        // sin conexión: se usan los avisos del teléfono
      }
    }
    alertsFromPhone = true;
    if (deviceId != null) return [];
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
    if (events.isNotEmpty && canReports) {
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

/// Inicio y fin de un día (fin = ahora si es hoy).
(DateTime, DateTime) dayRange(DateTime day) {
  final from = DateTime(day.year, day.month, day.day);
  final end = from.add(const Duration(days: 1));
  final now = DateTime.now();
  return (from, end.isAfter(now) ? now : end);
}
