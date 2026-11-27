import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_store.dart';
import 'app_version.dart';
import 'content_repository.dart';
import 'favorites_store.dart';
import 'google_auth.dart';
import 'models.dart';
import 'push_service.dart';
import 'reminders.dart';
import 'runa_api.dart';

export 'account_store.dart' show AccountSession, PlayerProfile;

class ReminderOutcome {
  const ReminderOutcome({required this.ok, required this.message});

  final bool ok;
  final String message;
}

/// Pestañas principales de la app.
/// Destinos de la app. Se agrupan en 5 módulos en la barra inferior:
/// Inicio · Competir (eventos, inscripción, resultados) · RUNA MATCH · Comunidad (noticias, amigos) · Perfil.
enum RunaTab { home, events, registration, room, results, match, feed, challenges, friends, community, profile }

enum RunaModule { home, compete, match, community, profile }

extension RunaTabModule on RunaTab {
  RunaModule get module => switch (this) {
        RunaTab.home => RunaModule.home,
        RunaTab.events || RunaTab.registration || RunaTab.room || RunaTab.results => RunaModule.compete,
        RunaTab.match => RunaModule.match,
        RunaTab.feed || RunaTab.challenges || RunaTab.friends || RunaTab.community => RunaModule.community,
        RunaTab.profile => RunaModule.profile,
      };
}

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({
    ContentRepository? repository,
    FavoritesStore? favorites,
    ReminderService? reminders,
    AccountStore? account,
    GoogleAuthService? google,
    RunaApi? api,
    bool? autoSync,
  })  : google = google ?? GoogleAuthService(),
        api = api ?? RunaApi(),
        autoSync = autoSync ?? !_runningTests,
        repository = repository ?? ContentRepository(),
        favorites = favorites ?? FavoritesStore(),
        reminders = reminders ?? ReminderService(),
        account = account ?? AccountStore() {
    this.favorites.addListener(_onFavoritesChanged);
    this.account.addListener(_onFavoritesChanged);
  }

  static const remindersKey = 'runa.reminders.events';

  /// Tiempo mínimo entre descargas automáticas del contenido. Evita
  /// sobrecargar la API: al abrir la app se usa la caché si es reciente y
  /// solo el gesto de «deslizar para actualizar» fuerza una descarga.
  static const freshFor = Duration(minutes: 15);

  final ContentRepository repository;
  final FavoritesStore favorites;
  final ReminderService reminders;
  final AccountStore account;
  final GoogleAuthService google;
  final RunaApi api;

  /// Notificaciones push (inactivas hasta configurar Firebase en firebase_config.dart).
  late final PushService push = PushService(api);

  /// Sincronización automática con el servidor (apagada en las pruebas).
  final bool autoSync;

  static bool get _runningTests => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Cierra la sesión local, la del servidor y la de Google.
  Future<void> signOut() async {
    playerPhoto = null;
    playerPhotoPath = null;
    missingRegistrationData = const [];
    activity = const ActivitySummary();
    tab.value = RunaTab.home;
    final token = account.session?.apiToken ?? '';
    if (token.isNotEmpty) await push.unregister(token);
    if (token.isNotEmpty) unawaited(api.logout(token));
    await google.signOut();
    await account.signOut();
  }

  // --- Sincronización casi en tiempo real ----------------------------------

  Timer? _syncTimer;

  /// El servidor exige una versión más nueva de la app (se muestra «Actualiza la app»).
  bool updateRequired = false;
  String updateUrl = '';
  String? _syncVersion;
  Duration _pollEvery = const Duration(seconds: 30);
  bool _foreground = true;
  bool _syncing = false;

  /// Consulta /estado (pocos bytes) y solo descarga el contenido o la cuenta
  /// cuando el servidor anuncia una versión nueva.
  Future<void> syncNow() async {
    if (!api.enabled || _syncing) return;
    _syncing = true;
    try {
      final status = await api.status();
      final mustUpdate = isOlderVersion(kAppVersion, status.minAppVersion);
      if (mustUpdate != updateRequired) {
        updateRequired = mustUpdate;
        updateUrl = status.appUrl;
        notifyListeners();
      }
      if (status.pollEvery != _pollEvery) {
        _pollEvery = status.pollEvery;
        _scheduleSync();
      }
      final changed = _syncVersion != null && _syncVersion != status.version;
      final firstSync = _syncVersion == null;
      _syncVersion = status.version;
      if (changed || (firstSync && _origin != ContentOrigin.remote)) {
        await refresh(force: true);
      }
      if (changed || firstSync) await refreshAccount();
    } catch (_) {
      // Sin conexión: se reintenta en el siguiente ciclo con lo guardado en el teléfono.
    } finally {
      _syncing = false;
    }
  }

  void _scheduleSync() {
    _syncTimer?.cancel();
    _activityTimer?.cancel();
    if (!autoSync || !api.enabled || !_foreground) return;
    _syncTimer = Timer.periodic(_pollEvery, (_) => syncNow());
    // Solicitudes de amistad, mensajes y avisos: cada 20 s con la app abierta (insignias del dock).
    _activityTimer = Timer.periodic(const Duration(seconds: 20), (_) => refreshActivity());
    unawaited(refreshActivity());
  }

  // --- Mini red social: actividad (solicitudes, mensajes y avisos) -----------------

  Timer? _activityTimer;
  bool _loadingActivity = false;

  /// Lo último que trajo /yo/notificaciones (vacío sin sesión).
  ActivitySummary activity = const ActivitySummary();

  Future<void> refreshActivity() async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty || _loadingActivity) return;
    _loadingActivity = true;
    try {
      final next = await api.activity(token);
      final changed = next.unread != activity.unread || next.unreadMessages != activity.unreadMessages || next.requests != activity.requests || next.items.length != activity.items.length;
      activity = next;
      if (changed) notifyListeners();
    } catch (_) {
      // Sin conexión: se reintenta en la siguiente vuelta.
    } finally {
      _loadingActivity = false;
    }
  }

  Future<void> markActivityRead() async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty || activity.unread == 0) return;
    try {
      await api.markActivityRead(token);
    } catch (_) {}
    await refreshActivity();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _scheduleSync();
      unawaited(syncNow());
    } else {
      _syncTimer?.cancel();
      _activityTimer?.cancel();
    }
  }

  // --- Cuenta en el servidor ------------------------------------------------

  String? accountError;

  /// Ruta versionada de la foto del jugador en el servidor (`/yo/foto?v=…`); null si no tiene.
  String? playerPhotoPath;

  /// Foto del jugador descargada (se vuelve a pedir solo cuando cambia su versión).
  Uint8List? playerPhoto;

  /// Lo que le falta al jugador para poder inscribirse (id_juego, cedula, foto…).
  List<String> missingRegistrationData = const [];

  bool get hasPlayerPhoto => playerPhotoPath != null;

  Future<void> _applyServerPlayer(Map<String, Object?> player, String token) async {
    final personal = player['datos_personales'];
    missingRegistrationData = personal is Map && personal['faltan'] is List
        ? [for (final item in personal['faltan'] as List) item.toString()]
        : const [];
    final path = player['foto_jugador'] is String ? player['foto_jugador'] as String : null;
    if (path != playerPhotoPath || (path != null && playerPhoto == null)) {
      playerPhotoPath = path;
      playerPhoto = path == null ? null : await api.playerPhoto(token);
    }
    notifyListeners();
  }

  /// Sube la foto del jugador al servidor y la muestra de inmediato.
  Future<void> uploadPlayerPhoto(Uint8List bytes, {String filename = 'foto.jpg'}) async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty) throw const RunaApiException('Ingresa con tu cuenta de Gmail para subir tu foto.');
    final player = await api.uploadPlayerPhoto(token, bytes, filename: filename);
    playerPhoto = bytes;
    playerPhotoPath = player['foto_jugador'] is String ? player['foto_jugador'] as String : playerPhotoPath;
    final personal = player['datos_personales'];
    if (personal is Map && personal['faltan'] is List) {
      missingRegistrationData = [for (final item in personal['faltan'] as List) item.toString()];
    }
    notifyListeners();
  }

  /// Envía el comprobante de pago de una inscripción y actualiza su estado.
  Future<void> uploadPaymentVoucher(String code, Uint8List bytes, {String filename = 'comprobante.jpg', String? reference}) async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty) throw const RunaApiException('Ingresa con tu cuenta de Gmail para enviar el comprobante.');
    await api.uploadPaymentVoucher(token, code, bytes, filename: filename, reference: reference);
    await refreshAccount();
  }

  /// Trae del servidor el perfil y las inscripciones vinculadas del jugador.
  Future<void> refreshAccount() async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty) return;
    try {
      final data = await api.me(token);
      await account.setRemoteRegistrations(RunaApi.registrationsFrom(data['inscripciones']));
      final player = data['jugador'];
      if (player is Map) {
        await account.mergeServerProfile(player.cast<String, Object?>());
        await _applyServerPlayer(player.cast<String, Object?>(), token);
      }
      accountError = null;
    } on RunaApiException catch (error) {
      if (error.unauthorized) {
        // Token vencido o anulado: se vuelve a pedir el ingreso.
        await account.signOut();
      }
      accountError = error.message;
      notifyListeners();
    }
  }

  /// Guarda el perfil de juego en el teléfono y, con sesión conectada, en el servidor.
  Future<String?> saveProfile(PlayerProfile profile) async {
    await account.saveProfile(profile);
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty) return null;
    final saved = account.profile;
    try {
      await api.updateProfile(token, gameId: saved?.gameId, nickname: saved?.nickname, canton: saved?.canton, phone: saved?.phone);
      return null;
    } on RunaApiException catch (error) {
      return error.message;
    }
  }

  /// Vincula las escuadras donde el jugador es capitán (ID de Free Fire + cédula, igual que el bot).
  Future<int> linkCaptain({required String gameId, required String cedula}) async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty) throw const RunaApiException('Ingresa con tu cuenta de Gmail para vincular tus escuadras.');
    final linked = await api.linkCaptain(token, gameId: gameId, cedula: cedula);
    await refreshAccount();
    return linked.length;
  }

  /// Borra los datos de la cuenta guardados en el teléfono y cierra sesión.
  Future<void> deleteLocalAccount() async {
    tab.value = RunaTab.home;
    await google.signOut();
    await account.clearLocalData();
  }

  /// Pestaña visible. Vive aquí (encima del `Navigator`) para que cualquier
  /// página, incluso las abiertas encima, pueda cambiarla.
  final ValueNotifier<RunaTab> tab = ValueNotifier(RunaTab.home);

  static const _reduceMotionKey = 'runa.reduce_motion';

  /// Preferencia del jugador: menos animaciones (además de la opción del sistema).
  bool reduceMotion = false;

  Future<void> setReduceMotion(bool value) async {
    reduceMotion = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_reduceMotionKey, value);
    } catch (_) {}
  }

  Content? _content;
  ContentOrigin? _origin;
  DateTime? _updatedAt;
  bool _loading = true;
  bool _refreshing = false;
  bool _initialized = false;
  String? _error;
  final Set<String> _reminderIds = <String>{};

  Content? get content => _content;
  ContentOrigin? get origin => _origin;
  DateTime? get updatedAt => _updatedAt;
  bool get loading => _loading;
  bool get refreshing => _refreshing;
  String? get error => _error;
  bool get hasContent => _content != null;

  late final VoidCallback _onFavoritesChanged = notifyListeners;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    _loading = true;
    notifyListeners();

    await favorites.load();
    await account.load();
    try {
      reduceMotion = (await SharedPreferences.getInstance()).getBool(_reduceMotionKey) ?? false;
    } catch (_) {}
    await _loadReminderIds();
    if (autoSync) unawaited(push.start(account));
    if (autoSync) {
      WidgetsBinding.instance.addObserver(this);
      _scheduleSync();
      // Primera comprobación sin bloquear el arranque (usa la caché mientras tanto).
      Future<void>.delayed(const Duration(seconds: 2), syncNow);
    }

    final cached = await repository.readCache();
    if (cached != null && !cached.content.isEmpty) {
      _apply(cached);
      _loading = false;
      notifyListeners();
      final age = DateTime.now().difference(cached.fetchedAt);
      // Caché reciente de la nube: no se vuelve a pedir a la API.
      if (repository.hasRemote && age < freshFor && age >= Duration.zero) {
        await _syncReminders();
        return;
      }
    }

    try {
      final fresh = await repository.refresh();
      _apply(fresh);
      _error = null;
    } catch (_) {
      if (_content == null) {
        _error =
            'No pudimos cargar la agenda. Revisa tu conexión e inténtalo de nuevo.';
      }
    } finally {
      _loading = false;
      notifyListeners();
    }

    await _syncReminders();
  }

  /// Descarga el contenido. Sin [force], se omite si la caché es reciente.
  Future<bool> refresh({bool force = true}) async {
    if (!force &&
        _updatedAt != null &&
        DateTime.now().difference(_updatedAt!) < freshFor &&
        _content != null) {
      return true;
    }
    if (_refreshing) return false;
    _refreshing = true;
    notifyListeners();

    var ok = false;
    try {
      final fresh = await repository.refresh();
      _apply(fresh);
      _error = null;
      ok = true;
    } catch (_) {
      _error = 'No pudimos actualizar el contenido.';
    } finally {
      _refreshing = false;
      notifyListeners();
    }
    if (ok) await _syncReminders();
    return ok;
  }

  void _apply(ContentSnapshot snapshot) {
    _content = snapshot.content;
    _origin = snapshot.origin;
    _updatedAt = snapshot.fetchedAt;
  }

  // --- Cuenta, inscripciones y avisos --------------------------------------

  bool get signedIn => account.signedIn;

  /// Inscripciones visibles: las creadas en este teléfono y las de la cuenta.
  /// Con sesión iniciada son las vinculadas a la cuenta en la API.
  List<Registration> get registrations {
    final items = <Registration>[...account.localRegistrations];
    final session = account.session;
    if (session == null) return items;
    if (session.connected) items.addAll(account.remoteRegistrations);
    return items;
  }

  Registration? get primaryRegistration {
    final items = registrations;
    if (items.isEmpty) return null;
    // La más avanzada primero: es la que tiene salas y cronograma.
    final sorted = [...items]..sort((a, b) => b.stage.index.compareTo(a.stage.index));
    return sorted.first;
  }

  /// Sin sesión no se muestran avisos personales (credenciales, validación).
  List<AppNotice> get notices {
    final all = _content?.notices ?? const <AppNotice>[];
    if (account.signedIn) return all;
    return all
        .where((n) => n.kind != NoticeKind.credentials && n.kind != NoticeKind.validation)
        .toList(growable: false);
  }

  /// Avisos sin leer del contenido + actividad social (solicitudes, mensajes, soporte).
  int get unreadNotices => notices.where((n) => !account.isNoticeRead(n.id)).length + activity.unread;

  AppNotice? get highlightedNotice {
    for (final notice in notices) {
      if (notice.highlight && !account.isNoticeRead(notice.id)) return notice;
    }
    return null;
  }

  Future<void> markAllNoticesRead() => account.markNoticesRead(notices.map((n) => n.id));

  Timer? _replyTimer;

  /// Envía un mensaje a soporte y agenda la respuesta automática mientras la
  /// mensajería real (API) está pendiente.
  /// El chat de soporte llega a la organización («Mensajes de la app» en el panel) cuando hay sesión de Gmail.
  bool get supportConnected => (account.session?.apiToken ?? '').isNotEmpty;

  Future<void> sendSupport(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final token = account.session?.apiToken ?? '';
    if (token.isNotEmpty) {
      await api.sendSupportMessage(token, clean);
      await refreshSupport();
      return;
    }
    await account.sendSupportMessage(clean);
    _replyTimer?.cancel();
    _replyTimer = Timer(const Duration(milliseconds: 1400), () {
      account.addSupportReply('Para que la organización te responda por este chat, ingresa con tu cuenta de Gmail en tu perfil.');
    });
  }

  /// Trae la conversación del servidor (se llama al abrir Soporte y cada pocos segundos mientras está abierto).
  bool _refreshingSupport = false;

  Future<void> refreshSupport() async {
    final token = account.session?.apiToken ?? '';
    if (token.isEmpty || _refreshingSupport) return;
    _refreshingSupport = true;
    try {
      final messages = await api.supportMessages(token);
      final current = account.chat;
      final same = messages.length == current.length &&
          (messages.isEmpty || (messages.last.text == current.last.text && messages.last.fromUser == current.last.fromUser));
      if (!same) await account.replaceChat(messages);
    } on RunaApiException {
      // Sin conexión: se mantiene la última copia guardada.
    } finally {
      _refreshingSupport = false;
    }
  }

  // --- Favoritos -----------------------------------------------------------

  bool isEventFavorite(String id) => favorites.isEventFavorite(id);

  bool isPhotoFavorite(String id) => favorites.isPhotoFavorite(id);

  Future<void> toggleEventFavorite(String id) => favorites.toggleEvent(id);

  Future<void> togglePhotoFavorite(String id) => favorites.togglePhoto(id);

  int get favoriteCount => favorites.count;

  // --- Recordatorios -------------------------------------------------------

  bool reminderOn(String eventId) => _reminderIds.contains(eventId);

  int get reminderCount => _reminderIds.length;

  Future<ReminderOutcome> toggleReminder(EventItem event) async {
    if (_reminderIds.contains(event.id)) {
      await reminders.cancelFor(event);
      _reminderIds.remove(event.id);
      await _persistReminderIds();
      notifyListeners();
      return const ReminderOutcome(
        ok: true,
        message: 'Recordatorio desactivado',
      );
    }

    if (!event.hasDate) {
      return const ReminderOutcome(
        ok: false,
        message: 'Este evento todavía no tiene una fecha confirmada.',
      );
    }
    if (reminderTimeFor(event) == null) {
      return const ReminderOutcome(
        ok: false,
        message: 'El evento ya está demasiado cerca para programar un aviso.',
      );
    }

    final scheduled = await reminders.scheduleFor(event);
    if (!scheduled) {
      return ReminderOutcome(
        ok: false,
        message: reminders.supported
            ? 'No pudimos programar el recordatorio. Revisa los permisos de notificaciones.'
            : 'Los recordatorios no están disponibles en esta plataforma.',
      );
    }

    _reminderIds.add(event.id);
    await _persistReminderIds();
    notifyListeners();
    return const ReminderOutcome(
      ok: true,
      message: 'Te avisaremos antes del evento',
    );
  }

  Future<void> _loadReminderIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _reminderIds
        ..clear()
        ..addAll(prefs.getStringList(remindersKey) ?? const <String>[]);
    } catch (_) {
      // Sin almacenamiento disponible.
    }
  }

  Future<void> _persistReminderIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(remindersKey, _reminderIds.toList()..sort());
    } catch (_) {
      // Se conserva en memoria durante la sesión.
    }
  }

  Future<void> _syncReminders() async {
    final content = _content;
    if (content == null || _reminderIds.isEmpty || !reminders.supported) return;

    final byId = <String, EventItem>{
      for (final event in content.events) event.id: event,
    };

    var changed = false;
    for (final id in _reminderIds.toList()) {
      final event = byId[id];
      if (event == null || reminderTimeFor(event) == null) {
        _reminderIds.remove(id);
        changed = true;
        continue;
      }
      await reminders.scheduleFor(event);
    }
    if (changed) await _persistReminderIds();
  }

  @override
  void dispose() {
    push.dispose();
    _syncTimer?.cancel();
    _activityTimer?.cancel();
    if (autoSync) WidgetsBinding.instance.removeObserver(this);
    api.dispose();
    _replyTimer?.cancel();
    tab.dispose();
    favorites.removeListener(_onFavoritesChanged);
    account.removeListener(_onFavoritesChanged);
    account.dispose();
    favorites.dispose();
    repository.dispose();
    super.dispose();
  }
}

/// Expone [AppState] al árbol de widgets y reconstruye al cambiar.
class RunaScope extends InheritedNotifier<AppState> {
  const RunaScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RunaScope>();
    assert(scope != null, 'RunaScope no encontrado en el árbol de widgets.');
    return scope!.notifier!;
  }
}
