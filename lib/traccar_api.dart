import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'package:elite_track/app_config.dart';
import 'package:elite_track/models.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);

  bool get unauthorized => statusCode == 401;
  bool get forbidden => statusCode == 403;

  @override
  String toString() => message;
}

/// Lee un recorrido fuera del hilo de la pantalla, ordenado por hora y solo con
/// lo que usa la app: varios días pueden traer decenas de miles de posiciones.
List<Map<String, dynamic>> parseRoute(Uint8List body) {
  const keys = ['id', 'deviceId', 'valid', 'fixTime', 'latitude', 'longitude', 'speed', 'course', 'address'];
  const extra = ['motion', 'ignition', 'totalDistance'];
  final rows = <(DateTime, Map<String, dynamic>)>[];
  for (final e in jsonDecode(utf8.decode(body)) as List) {
    final time = DateTime.tryParse(e['fixTime'] ?? '');
    if (time == null) continue;
    final attributes = (e['attributes'] as Map?) ?? const {};
    rows.add((
      time,
      {
        for (final k in keys) k: e[k],
        'attributes': {
          for (final k in extra)
            if (attributes[k] != null) k: attributes[k],
        },
      }
    ));
  }
  rows.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final r in rows) r.$2];
}

/// Cliente de la API REST de Traccar.
///
/// La sesión es la cookie JSESSIONID de /api/session, la misma que usa la web.
/// Para no pedir la contraseña cada vez se guarda un token de /api/session/token
/// (como hace la web dentro de Traccar Manager) y con él se recupera la sesión.
class TraccarApi {
  TraccarApi._();
  static final TraccarApi instance = TraccarApi._();

  static const _tokenKey = 'login_token';
  final _storage = const FlutterSecureStorage();
  final _client = http.Client();

  String? _sessionCookie;
  User? user;

  Uri get baseUri => AppConfig.serverUri;
  String? get sessionCookie => _sessionCookie;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final uri = baseUri.resolve(path);
    if (query == null) return uri;
    return uri.replace(queryParameters: query);
  }

  Map<String, String> _headers({bool json = false, bool form = false}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        if (form) 'Content-Type': 'application/x-www-form-urlencoded',
        if (_sessionCookie != null) 'Cookie': _sessionCookie!,
      };

  void _captureCookie(http.Response response) {
    final header = response.headers['set-cookie'];
    if (header == null) return;
    final match = RegExp(r'JSESSIONID=([^;]+)').firstMatch(header);
    if (match != null) {
      _sessionCookie = 'JSESSIONID=${match.group(1)}';
    }
  }

  ApiException _error(http.Response response) {
    final body = response.body.trim();
    final text = switch (response.statusCode) {
      401 => 'Usuario o contraseña incorrectos',
      403 => 'Tu perfil no tiene acceso a esta información',
      _ => body.isNotEmpty && body.length < 200
          ? body
          : 'Error del servidor (${response.statusCode})',
    };
    return ApiException(response.statusCode, text);
  }

  // ── Sesión ─────────────────────────────────────────────

  Future<User> login(String email, String password) async {
    final response = await _client.post(
      _uri('api/session'),
      headers: _headers(form: true),
      body: {'email': email, 'password': password},
    );
    if (response.statusCode != 200) throw _error(response);
    _captureCookie(response);
    user = User(jsonDecode(response.body));
    await _saveLoginToken();
    return user!;
  }

  Future<void> _saveLoginToken() async {
    try {
      final expiration =
          DateTime.now().toUtc().add(const Duration(days: 180)).toIso8601String();
      final response = await _client.post(
        _uri('api/session/token'),
        headers: _headers(form: true),
        body: {'expiration': expiration},
      );
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        await _storage.write(key: _tokenKey, value: response.body.trim());
      }
    } catch (_) {
      // Sin token la app pedirá la contraseña la próxima vez.
    }
  }

  /// Recupera la sesión con el token guardado. Devuelve null si no hay token
  /// o si el servidor lo rechaza.
  Future<User?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return null;
    final response = await _client.get(
      _uri('api/session', {'token': token}),
      headers: _headers(),
    );
    if (response.statusCode == 401 || response.statusCode == 400) {
      await _storage.delete(key: _tokenKey);
      return null;
    }
    if (response.statusCode != 200) throw _error(response);
    _captureCookie(response);
    user = User(jsonDecode(response.body));
    return user;
  }

  Future<User> refreshUser() async {
    final data = await _getJson('api/session');
    user = User(data as Map<String, dynamic>);
    return user!;
  }

  Future<void> logout() async {
    final token = await _storage.read(key: _tokenKey);
    try {
      if (token != null) {
        await _client.post(
          _uri('api/session/token/revoke'),
          headers: _headers(form: true),
          body: {'token': token},
        );
      }
      await _client.delete(_uri('api/session'), headers: _headers());
    } catch (_) {
      // Se cierra la sesión local igual.
    }
    await _storage.delete(key: _tokenKey);
    _sessionCookie = null;
    user = null;
  }

  // ── Peticiones con reintento de sesión ─────────────────

  Future<http.Response> _send(
    Future<http.Response> Function() request,
  ) async {
    var response = await request();
    if (response.statusCode == 401 && await restoreSession() != null) {
      response = await request();
    }
    return response;
  }

  Future<dynamic> _getJson(String path, [Map<String, dynamic>? query]) async {
    final response =
        await _send(() => _client.get(_uri(path, query), headers: _headers()));
    if (response.statusCode != 200) throw _error(response);
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  // ── Datos ──────────────────────────────────────────────

  /// Baja el archivo de un documento a [target] sin cargarlo entero en memoria.
  /// [onProgress] recibe de 0 a 1 cuando el servidor dice el tamaño.
  Future<void> downloadDocument(int id, File target, {void Function(double)? onProgress}) async {
    Future<http.StreamedResponse> open() => _client.send(
        http.Request('GET', _uri('gestion/api/documentos/$id/archivo'))..headers.addAll({..._headers(), 'Accept': '*/*'}));
    var response = await open();
    if (response.statusCode == 401 && await restoreSession() != null) {
      await response.stream.drain<void>();
      response = await open();
    }
    if (response.statusCode != 200) {
      throw _error(await http.Response.fromStream(response));
    }
    final part = File('${target.path}.part');
    final sink = part.openWrite();
    final total = response.contentLength ?? 0;
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call(received / total);
      }
      await sink.close();
    } catch (_) {
      await sink.close();
      if (await part.exists()) await part.delete();
      rethrow;
    }
    await part.rename(target.path);
  }

  /// Una página de documentos de vehículos (módulo Gestión, /gestion/api).
  Future<Map<String, dynamic>> documents({int from = 0, int limit = 100}) async {
    final data = await _getJson('gestion/api/documentos', {
      'limite': '$limit',
      'desde': '$from',
    });
    return data as Map<String, dynamic>;
  }

  Future<List<Device>> devices() async {
    final data = await _getJson('api/devices') as List;
    return data
        .map((e) => Device(e as Map<String, dynamic>))
        .where((d) => !d.disabled)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Eventos de los dispositivos del usuario (requiere el menú "reports").
  Future<List<TraccarEvent>> events({Duration window = const Duration(hours: 24)}) async {
    final to = DateTime.now().toUtc();
    final from = to.subtract(window);
    final data = await _getJson('api/reports/events', {
      'from': from.toIso8601String(),
      'to': to.toIso8601String(),
    }) as List;
    return data.map((e) => TraccarEvent(e as Map<String, dynamic>)).toList()
      ..sort((a, b) => (b.eventTime ?? DateTime(0)).compareTo(a.eventTime ?? DateTime(0)));
  }

  Future<TraccarEvent> event(int id) async =>
      TraccarEvent(await _getJson('api/events/$id') as Map<String, dynamic>);

  /// Eventos de un período (requiere el menú "reports").
  Future<List<TraccarEvent>> eventsBetween(DateTime from, DateTime to, {int? deviceId}) async {
    final data = await _getJson('api/reports/events', {
      'from': from.toUtc().toIso8601String(),
      'to': to.toUtc().toIso8601String(),
      if (deviceId != null) 'deviceId': '$deviceId',
    }) as List;
    return data.map((e) => TraccarEvent(e as Map<String, dynamic>)).toList()
      ..sort((a, b) => (b.eventTime ?? DateTime(0)).compareTo(a.eventTime ?? DateTime(0)));
  }

  /// Eventos del módulo de Alertas de la plataforma (solo los de las alertas
  /// configuradas allí). Con [assigned], la consulta de solo lectura de los
  /// vehículos asignados (no pide el menú "alerts"); si no, la del módulo.
  Future<List<Map<String, dynamic>>> alertEvents(DateTime from, DateTime to,
      {int? deviceId, bool assigned = false}) async {
    final data = await _getJson(assigned ? 'api/alert-events/assigned' : 'api/alert-events', {
      'dateFrom': from.toUtc().toIso8601String(),
      'dateTo': to.toUtc().toIso8601String(),
      'limit': '500',
      if (deviceId != null) 'deviceId': '$deviceId',
    }) as List;
    return data.cast<Map<String, dynamic>>();
  }

  /// Alertas configuradas en el módulo de Alertas de la plataforma.
  Future<List<Map<String, dynamic>>> alertConfigs() async {
    final data = await _getJson('api/alerts') as List;
    return data.cast<Map<String, dynamic>>();
  }

  /// Última posición de cada vehículo del usuario.
  Future<List<Position>> latestPositions() async {
    final data = await _getJson('api/positions') as List;
    return data.map((e) => Position(e as Map<String, dynamic>)).toList();
  }

  Future<Position?> position(int id) async {
    final data = await _getJson('api/positions', {'id': '$id'}) as List;
    if (data.isEmpty) return null;
    return Position(data.first as Map<String, dynamic>);
  }

  /// Recorrido de un vehículo entre dos fechas.
  Future<List<Position>> route(int deviceId, DateTime from, DateTime to) async {
    final response = await _send(() => _client.get(
        _uri('api/positions', {
          'deviceId': '$deviceId',
          'from': from.toUtc().toIso8601String(),
          'to': to.toUtc().toIso8601String(),
        }),
        headers: _headers()));
    if (response.statusCode != 200) throw _error(response);
    return (await compute(parseRoute, response.bodyBytes)).map(Position.new).toList();
  }

  /// Paradas del reporte del servidor (requiere el menú "reports").
  Future<List<Stop>> stops(int deviceId, DateTime from, DateTime to) async {
    final data = await _getJson('api/reports/stops', {
      'deviceId': '$deviceId',
      'from': from.toUtc().toIso8601String(),
      'to': to.toUtc().toIso8601String(),
    }) as List;
    return data.map((e) => Stop.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Distancia (metros) y horas de motor del resumen del servidor (requiere "reports").
  Future<Map<String, dynamic>?> summary(int deviceId, DateTime from, DateTime to) async {
    final data = await _getJson('api/reports/summary', {
      'deviceId': '$deviceId',
      'from': from.toUtc().toIso8601String(),
      'to': to.toUtc().toIso8601String(),
    }) as List;
    if (data.isEmpty) return null;
    return data.first as Map<String, dynamic>;
  }

  /// Geocercas que el usuario puede ver, con sus carpetas. Usa la vista de
  /// lectura de la plataforma (incluye las heredadas por carpeta); si el
  /// servidor no la tiene, la lista directa sin carpetas.
  Future<(List<GeofenceFolder>, List<Geofence>)> geofences() async {
    try {
      final data = await _getJson('api/geofences/read-access') as Map<String, dynamic>;
      final folders = ((data['folders'] as List?) ?? [])
          .map((e) => GeofenceFolder.fromJson(e as Map<String, dynamic>))
          .toList();
      final geofences = ((data['geofences'] as List?) ?? []).map((e) {
        final entry = e as Map<String, dynamic>;
        return Geofence({
          ...(entry['geofence'] as Map<String, dynamic>),
          'folderId': entry['folderId'],
        });
      }).toList();
      return (folders, geofences);
    } on ApiException catch (e) {
      if (e.unauthorized) rethrow;
    }
    final data = await _getJson('api/geofences') as List;
    return (<GeofenceFolder>[], data.map((e) => Geofence(e as Map<String, dynamic>)).toList());
  }

  /// Alertas (notificaciones) del usuario; con [deviceId] o [groupId], las
  /// vinculadas a ese vehículo o grupo.
  Future<List<NotificationRule>> notificationRules({int? deviceId, int? groupId}) async {
    final data = await _getJson('api/notifications', {
      if (deviceId != null) 'deviceId': '$deviceId',
      if (groupId != null) 'groupId': '$groupId',
    }) as List;
    return data.map((e) => NotificationRule(e as Map<String, dynamic>)).toList();
  }

  /// Comandos guardados en la plataforma que el equipo de este vehículo admite.
  Future<List<SavedCommand>> savedCommands(int deviceId) async {
    final data = await _getJson('api/commands/send', {'deviceId': '$deviceId'}) as List;
    return data.map((e) => SavedCommand(e as Map<String, dynamic>)).toList();
  }

  /// Envía un comando guardado. Devuelve true si quedó en cola (equipo
  /// desconectado) y false si se envió al momento.
  Future<bool> sendSavedCommand(int deviceId, SavedCommand command) async {
    final response = await _send(() => _client.post(
          _uri('api/commands/send'),
          headers: _headers(json: true),
          body: jsonEncode({'id': command.id, 'deviceId': deviceId}),
        ));
    if (response.statusCode == 202) return true;
    if (response.statusCode != 200) throw _error(response);
    return false;
  }

  /// Datos públicos del servidor (por ejemplo, si puede enviar correos).
  Future<Map<String, dynamic>> server() async =>
      await _getJson('api/server') as Map<String, dynamic>;

  /// Dirección del WebSocket de la web (/api/socket).
  Uri get socketUri => baseUri
      .replace(scheme: baseUri.scheme == 'https' ? 'wss' : 'ws')
      .resolve('api/socket');

  /// Agrega el token FCM al atributo notificationTokens del usuario,
  /// igual que NativeInterface.js de la web (conserva los 2 anteriores).
  Future<void> registerNotificationToken(String token) async {
    final current = await refreshUser();
    final tokens = current.notificationTokens;
    if (tokens.contains(token)) return;
    final updated = [...tokens.skip(tokens.length > 2 ? tokens.length - 2 : 0), token];
    await _updateTokens(current, updated);
  }

  Future<void> unregisterNotificationToken(String token) async {
    final current = await refreshUser();
    final tokens = current.notificationTokens;
    if (!tokens.contains(token)) return;
    await _updateTokens(current, tokens.where((t) => t != token).toList());
  }

  Future<void> _updateTokens(User current, List<String> tokens) async {
    final body = Map<String, dynamic>.from(current.json);
    final attributes = current.attributes;
    if (tokens.isEmpty) {
      attributes.remove('notificationTokens');
    } else {
      attributes['notificationTokens'] = tokens.join(',');
    }
    body['attributes'] = attributes;
    final response = await _send(() => _client.put(
          _uri('api/users/${current.id}'),
          headers: _headers(json: true),
          body: jsonEncode(body),
        ));
    if (response.statusCode != 200) throw _error(response);
    user = User(jsonDecode(utf8.decode(response.bodyBytes)));
  }
}
