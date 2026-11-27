import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'account_store.dart';
import 'firebase_config.dart';
import 'runa_api.dart';

/// Notificaciones push (Firebase Cloud Messaging).
///
/// - Al haber sesión, pide permiso y registra el token del teléfono en el servidor (`POST /yo/push`).
/// - Al cerrar sesión lo borra (`DELETE /yo/push`).
/// - Con la app abierta, muestra el aviso como notificación local (Android no lo hace solo).
/// - Al tocar una notificación llama a [onOpen] con sus datos.
///
/// Si Firebase no está configurado ([RunaFirebaseConfig.current] es null) no hace nada.
class PushService {
  PushService(this.api);

  final RunaApi api;

  static const _channel = AndroidNotificationChannel('runa_social', 'Mensajes y avisos', description: 'Mensajes, amistades, salas y avisos de Runa Fire', importance: Importance.high);

  /// Se llama al tocar una notificación push (con sus datos: tipo, jugador_id, grupo_id…).
  void Function(Map<String, String> data)? onOpen;

  bool _ready = false;
  String? _token;
  String _registeredFor = '';
  AccountStore? _account;
  final _local = FlutterLocalNotificationsPlugin();
  final _subs = <StreamSubscription<Object?>>[];

  bool get ready => _ready;

  Future<void> start(AccountStore account) async {
    final options = RunaFirebaseConfig.current;
    if (options == null || _ready) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
      _ready = true;
    } catch (error) {
      debugPrint('Push: Firebase no inició ($error)');
      return;
    }
    _account = account;
    final messaging = FirebaseMessaging.instance;
    try {
      await _local.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('@mipmap/launcher_icon'), iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false)),
        onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
      );
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_channel);
      // iOS muestra el aviso aunque la app esté abierta.
      await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    } catch (_) {}

    _subs
      ..add(FirebaseMessaging.onMessage.listen(_showForeground))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpen?.call(_data(m))))
      ..add(messaging.onTokenRefresh.listen((t) {
        _token = t;
        _registeredFor = '';
        unawaited(_sync());
      }));
    final initial = await messaging.getInitialMessage().catchError((Object _) => null);
    if (initial != null) {
      // Se abrió la app tocando una notificación: se espera al primer cuadro.
      Timer(const Duration(milliseconds: 600), () => onOpen?.call(_data(initial)));
    }
    account.addListener(_onAccount);
    await _sync();
  }

  void _onAccount() => unawaited(_sync());

  /// Registra el teléfono para el jugador con sesión (una vez por sesión).
  Future<void> _sync() async {
    final session = _account?.session;
    final apiToken = session?.apiToken ?? '';
    if (!_ready || apiToken.isEmpty || _registeredFor == apiToken) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      _token ??= await FirebaseMessaging.instance.getToken();
      final token = _token;
      if (token == null || token.isEmpty) return;
      await api.registerPushToken(apiToken, token, platform: _platform);
      _registeredFor = apiToken;
    } catch (error) {
      debugPrint('Push: no se pudo registrar ($error)');
    }
  }

  /// Antes de cerrar sesión: el teléfono deja de recibir avisos de esa cuenta.
  Future<void> unregister(String apiToken) async {
    final token = _token;
    _registeredFor = '';
    if (!_ready || token == null || apiToken.isEmpty) return;
    await api.unregisterPushToken(apiToken, token).catchError((Object _) {});
  }

  Future<void> _showForeground(RemoteMessage message) async {
    final n = message.notification;
    if (n == null || defaultTargetPlatform != TargetPlatform.android) return;
    final data = _data(message);
    try {
      await _local.show(
        message.hashCode & 0x7fffffff,
        n.title,
        n.body,
        NotificationDetails(android: AndroidNotificationDetails(_channel.id, _channel.name, channelDescription: _channel.description, importance: Importance.high, priority: Priority.high)),
        payload: Uri(queryParameters: data).query,
      );
    } catch (_) {}
  }

  void _openPayload(String? payload) {
    if (payload == null) return;
    try {
      onOpen?.call(Uri.splitQueryString(payload));
    } catch (_) {}
  }

  static Map<String, String> _data(RemoteMessage m) => {for (final e in m.data.entries) e.key: '${e.value}'};

  static String get _platform {
    try {
      return Platform.isIOS ? 'ios' : 'android';
    } catch (_) {
      return 'android';
    }
  }

  void dispose() {
    _account?.removeListener(_onAccount);
    for (final s in _subs) {
      unawaited(s.cancel());
    }
  }
}
