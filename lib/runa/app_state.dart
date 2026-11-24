import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_store.dart';
import 'content_repository.dart';
import 'favorites_store.dart';
import 'google_auth.dart';
import 'models.dart';
import 'reminders.dart';

export 'account_store.dart' show AccountSession, PlayerProfile;

class ReminderOutcome {
  const ReminderOutcome({required this.ok, required this.message});

  final bool ok;
  final String message;
}

/// Pestañas principales de la app.
enum RunaTab { home, events, registration, results, community }

class AppState extends ChangeNotifier {
  AppState({
    ContentRepository? repository,
    FavoritesStore? favorites,
    ReminderService? reminders,
    AccountStore? account,
    GoogleAuthService? google,
  })  : google = google ?? GoogleAuthService(),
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

  /// Cierra la sesión local y la de Google.
  Future<void> signOut() async {
    tab.value = RunaTab.home;
    await google.signOut();
    await account.signOut();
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
    await _loadReminderIds();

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

  /// Inscripciones visibles: las creadas en este teléfono y, con sesión, la
  /// de la cuenta (hoy la de demostración del JSON).
  List<Registration> get registrations {
    final items = <Registration>[...account.localRegistrations];
    final demo = _content?.demoRegistration;
    if (account.signedIn && demo != null) items.add(demo);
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

  int get unreadNotices => notices.where((n) => !account.isNoticeRead(n.id)).length;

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
  Future<void> sendSupport(String text) async {
    await account.sendSupportMessage(text);
    _replyTimer?.cancel();
    _replyTimer = Timer(const Duration(milliseconds: 1400), () {
      final hours = _content?.brand.supportHours ?? '';
      account.addSupportReply(
        'Recibimos tu mensaje. Un organizador de Runa Fire te responderá por este chat'
        '${hours.isEmpty ? '' : ' ($hours)'}. Si es sobre tu inscripción, incluye tu código.',
      );
    });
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
