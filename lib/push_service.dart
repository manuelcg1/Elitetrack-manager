import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/firebase_options.dart';
import 'package:elite_track/traccar_api.dart';

/// Aviso recibido por push, guardado en el teléfono para la lista de alertas
/// (sirve también a perfiles que no tienen acceso a los reportes del servidor).
class PushRecord {
  final String title;
  final String body;
  final int? eventId;
  final DateTime received;

  /// Avisos del módulo de Alertas: posición y vehículo de la alerta.
  final int? positionId;
  final int? deviceId;

  PushRecord(this.title, this.body, this.eventId, this.received, {this.positionId, this.deviceId});

  /// Se puede abrir su ubicación.
  bool get hasLocation => eventId != null || positionId != null;

  Map<String, dynamic> toJson() => {
        'title': title,
        'body': body,
        'eventId': eventId,
        'positionId': positionId,
        'deviceId': deviceId,
        'received': received.toIso8601String(),
      };

  factory PushRecord.fromJson(Map<String, dynamic> json) => PushRecord(
        json['title'] ?? '',
        json['body'] ?? '',
        (json['eventId'] as num?)?.toInt(),
        DateTime.tryParse(json['received'] ?? '') ?? DateTime.now(),
        positionId: (json['positionId'] as num?)?.toInt(),
        deviceId: (json['deviceId'] as num?)?.toInt(),
      );

  /// Admite los dos formatos del servidor: con "notification" (Android dibuja
  /// el aviso) o solo datos (notificator.firebase.androidDataOnly).
  factory PushRecord.fromMessage(RemoteMessage message) {
    int? number(String key) => int.tryParse(message.data[key]?.toString() ?? '');
    final positionId = number('positionId');
    return PushRecord(
      message.notification?.title ?? message.data['title']?.toString() ?? 'EliteTrack',
      message.notification?.body ?? message.data['body']?.toString() ?? '',
      number('eventId'),
      message.sentTime ?? DateTime.now(),
      positionId: positionId != null && positionId > 0 ? positionId : null,
      deviceId: number('deviceId'),
    );
  }
}

class PushHistory {
  static const _key = 'push_history';
  static const _limit = 100;

  static Future<List<PushRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return (prefs.getStringList(_key) ?? [])
        .map((e) => PushRecord.fromJson(jsonDecode(e)))
        .toList();
  }

  static Future<void> add(PushRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final list = prefs.getStringList(_key) ?? [];
    list.insert(0, jsonEncode(record.toJson()));
    await prefs.setStringList(_key, list.take(_limit).toList());
  }

  /// Los avisos guardados son del usuario que inició sesión: si entra otro
  /// usuario en este teléfono, se borran.
  static Future<void> useFor(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getInt('push_history_user') != userId) {
      await prefs.remove(_key);
      await prefs.setInt('push_history_user', userId);
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

/// Mensajes que llegan con la app cerrada o en segundo plano. Si traen
/// "notification", Android ya mostró el aviso y aquí solo se guarda. Si son solo
/// datos, la app dibuja el aviso con el logo a color.
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final record = PushRecord.fromMessage(message);
  await PushHistory.add(record);
  if (message.notification == null && message.data['title'] != null) {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notify'),
      ),
    );
    await plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(PushService.channel);
    await showAlertNotification(plugin, record, message.hashCode);
  }
}

/// Aviso de alerta con la marca: ícono pequeño en verde (Android lo dibuja de
/// un solo color) y el logo a color a la derecha.
Future<void> showAlertNotification(
    FlutterLocalNotificationsPlugin plugin, PushRecord record, int id) {
  final channel = PushService.channel;
  return plugin.show(
    id: id,
    title: record.title,
    body: record.body,
    payload: jsonEncode(record.toJson()),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_notify',
        color: const Color(0xFF1E8C0A),
        largeIcon: const DrawableResourceAndroidBitmap('ic_logo_color'),
        sound: channel.sound,
        styleInformation: BigTextStyleInformation(record.body),
      ),
    ),
  );
}

class PushService {
  PushService._();
  static final PushService instance = PushService._();

  final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();

  /// Aviso que el usuario tocó (para abrir la ubicación de la alerta).
  final openEvent = StreamController<PushRecord>.broadcast();

  /// Avisa a la lista de alertas que llegó algo nuevo.
  final received = ValueNotifier<int>(0);

  PushRecord? _pending;
  StreamSubscription<String>? _tokenSubscription;

  static const channel = AndroidNotificationChannel(
    AppConfig.notificationChannelId,
    AppConfig.notificationChannelName,
    description: 'Alarmas y avisos de tus vehículos',
    importance: Importance.high,
    playSound: true,
    sound: RawResourceAndroidNotificationSound(AppConfig.notificationSound),
  );

  /// Se llama al iniciar la app, antes del login: crea el canal con el sonido
  /// de la empresa para que también suenen los avisos con la app cerrada.
  Future<void> init() async {
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notify'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final record = _fromPayload(response.payload);
        if (record != null) _emitOpen(record);
      },
    );
    final android = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(channel);

    // App abierta desde una notificación local (aviso recibido en primer plano).
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      _pending = _fromPayload(launch?.notificationResponse?.payload) ?? _pending;
    }

    // App abierta desde una notificación de Firebase con la app cerrada.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _pending = PushRecord.fromMessage(initial);

    FirebaseMessaging.onMessageOpenedApp.listen((message) => _emitOpen(PushRecord.fromMessage(message)));

    // En primer plano Firebase no muestra nada: se muestra con el mismo canal.
    FirebaseMessaging.onMessage.listen(_showForeground);
  }

  /// El payload de los avisos locales: el aviso en JSON (versiones
  /// anteriores guardaban solo el eventId).
  static PushRecord? _fromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    final id = int.tryParse(payload);
    if (id != null) return PushRecord('EliteTrack', '', id, DateTime.now());
    try {
      return PushRecord.fromJson(jsonDecode(payload) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void _emitOpen(PushRecord record) {
    if (openEvent.hasListener) {
      openEvent.add(record);
    } else {
      _pending = record;
    }
  }

  /// Aviso pendiente de abrir (la app se abrió tocando una notificación).
  PushRecord? takePendingEvent() {
    final record = _pending;
    _pending = null;
    return record;
  }

  Future<void> _showForeground(RemoteMessage message) async {
    final record = PushRecord.fromMessage(message);
    await PushHistory.add(record);
    received.value++;
    if (message.notification == null && message.data['title'] == null) return;
    await showAlertNotification(_local, record, message.hashCode);
  }

  /// Muestra un aviso de prueba con el canal y el sonido de la empresa.
  Future<void> testSound() async {
    await _messaging.requestPermission();
    await showAlertNotification(
      _local,
      PushRecord('Prueba de alerta EliteTrack',
          'Así se verán y sonarán las alertas de tus vehículos.', null, DateTime.now()),
      7001,
    );
  }

  /// true si el usuario permitió las notificaciones.
  Future<bool> notificationsAllowed() async {
    final settings = await _messaging.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Tras el login: pide permiso y registra el token en notificationTokens.
  /// Devuelve un mensaje de error para mostrar, o null si todo salió bien.
  Future<String?> registerForUser() async {
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return 'Las notificaciones están desactivadas para EliteTrack. '
            'Actívalas en los ajustes del teléfono para recibir alertas.';
      }
      final token = await _messaging.getToken();
      if (token == null) return 'No se pudo obtener el token de notificaciones';
      await TraccarApi.instance.registerNotificationToken(token);
      _tokenSubscription ??= _messaging.onTokenRefresh.listen((newToken) {
        TraccarApi.instance.registerNotificationToken(newToken).catchError(
            (e) => developer.log('Token refresh failed', error: e));
      });
      return null;
    } on ApiException catch (e) {
      developer.log('Failed to register token', error: e);
      return 'No se pudo activar el push en tu usuario: ${e.message}';
    } catch (e) {
      developer.log('Failed to register token', error: e);
      return 'No se pudo activar el push: $e';
    }
  }

  /// Al cerrar sesión: quita el token del usuario para que no le lleguen
  /// avisos a este teléfono.
  Future<void> unregisterForUser() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await TraccarApi.instance.unregisterNotificationToken(token);
      }
    } catch (e) {
      developer.log('Failed to unregister token', error: e);
    }
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;
    await PushHistory.clear();
  }
}
