import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Sesión del jugador en el teléfono.
class AccountSession {
  const AccountSession({
    required this.code,
    required this.displayName,
    this.demo = true,
    this.email = '',
    this.photoUrl,
  });

  /// Código de inscripción o usuario con el que ingresó.
  final String code;
  final String displayName;

  /// Correo de Gmail cuando ingresó con Google.
  final String email;
  final String? photoUrl;

  bool get google => email.isNotEmpty;

  /// Clave con la que se guarda el perfil de juego de esta cuenta.
  String get key => google ? email : code;

  String get initials {
    // «Jaguares de Napo» → JN: se omiten los conectores.
    const connectors = {'de', 'del', 'la', 'las', 'los', 'el', 'y'};
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty && !connectors.contains(p.toLowerCase()))
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// `true` mientras el ingreso no esté validado por la API.
  final bool demo;

  Map<String, Object?> toJson() => {
        'codigo': code,
        'nombre': displayName,
        'demo': demo,
        'correo': email,
        if (photoUrl != null) 'foto': photoUrl,
      };

  static AccountSession? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final code = raw['codigo'];
    final name = raw['nombre'];
    if (code is! String || code.isEmpty) return null;
    return AccountSession(
      code: code,
      displayName: name is String && name.isNotEmpty ? name : code,
      demo: raw['demo'] != false,
      email: raw['correo'] is String ? raw['correo'] as String : '',
      photoUrl: raw['foto'] is String ? raw['foto'] as String : null,
    );
  }
}

/// Datos de juego vinculados a la cuenta (Gmail o código).
class PlayerProfile {
  const PlayerProfile({
    this.gameId = '',
    this.nickname = '',
    this.canton = '',
    this.phone = '',
    this.linkedAt,
  });

  /// ID de jugador de Free Fire (8 a 12 dígitos).
  final String gameId;
  final String nickname;
  final String canton;

  /// WhatsApp para avisos de la organización (opcional).
  final String phone;
  final DateTime? linkedAt;

  bool get linked => gameId.isNotEmpty;

  /// `123456789` → `123 456 789` para leerlo y dictarlo con facilidad.
  String get formattedId {
    final buffer = StringBuffer();
    for (var i = 0; i < gameId.length; i++) {
      if (i > 0 && (gameId.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(gameId[i]);
    }
    return buffer.toString();
  }

  Map<String, Object?> toJson() => {
        'id_juego': gameId,
        'apodo': nickname,
        'canton': canton,
        'telefono': phone,
        if (linkedAt != null) 'vinculado': linkedAt!.toIso8601String(),
      };

  static PlayerProfile? tryParse(Object? raw) {
    if (raw is! Map) return null;
    String text(Object? v) => v is String ? v : (v == null ? '' : '$v');
    return PlayerProfile(
      gameId: text(raw['id_juego']),
      nickname: text(raw['apodo']),
      canton: text(raw['canton']),
      phone: text(raw['telefono']),
      linkedAt: DateTime.tryParse(text(raw['vinculado'])),
    );
  }
}

/// Todo lo que el jugador genera en el teléfono y debe sobrevivir a reinicios:
/// sesión, inscripciones enviadas, avisos leídos y conversación con soporte.
///
/// **Integración con la API (pendiente):** cada método que hoy escribe solo en
/// `SharedPreferences` está marcado con `API:` y el endpoint previsto. Al
/// conectar la web se mantiene esta caché como respaldo sin conexión.
class AccountStore extends ChangeNotifier {
  AccountStore({SharedPreferences? preferences}) : _prefs = preferences;

  static const sessionKey = 'runa.account.session';
  static const registrationsKey = 'runa.account.registrations';
  static const readNoticesKey = 'runa.account.notices.read';
  static const chatKey = 'runa.account.support.chat';
  static const welcomeKey = 'runa.account.welcome.seen';
  static const profilesKey = 'runa.account.profiles';

  SharedPreferences? _prefs;
  AccountSession? _session;
  final List<Registration> _registrations = [];
  final Set<String> _readNotices = <String>{};
  final List<ChatMessage> _chat = [];
  bool _welcomeSeen = false;
  final Map<String, PlayerProfile> _profiles = {};

  AccountSession? get session => _session;
  bool get signedIn => _session != null;
  bool get welcomeSeen => _welcomeSeen;
  List<Registration> get localRegistrations => List.unmodifiable(_registrations);
  Set<String> get readNotices => Set.unmodifiable(_readNotices);
  List<ChatMessage> get chat => List.unmodifiable(_chat);

  /// Perfil de juego de la cuenta activa (se conserva por cuenta, así al
  /// volver a ingresar con el mismo Gmail el ID sigue vinculado).
  PlayerProfile? get profile => _session == null ? null : _profiles[_session!.key];

  Future<void> load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final prefs = _prefs!;
      _session = AccountSession.tryParse(_decode(prefs.getString(sessionKey)));
      _welcomeSeen = prefs.getBool(welcomeKey) ?? false;
      _readNotices
        ..clear()
        ..addAll(prefs.getStringList(readNoticesKey) ?? const []);
      _registrations
        ..clear()
        ..addAll(_decodeList(prefs.getString(registrationsKey))
            .map(Registration.tryParse)
            .whereType<Registration>());
      _chat
        ..clear()
        ..addAll(_decodeList(prefs.getString(chatKey))
            .map(ChatMessage.tryParse)
            .whereType<ChatMessage>());
      _profiles.clear();
      final profiles = _decode(prefs.getString(profilesKey));
      if (profiles is Map) {
        profiles.forEach((key, value) {
          final parsed = PlayerProfile.tryParse(value);
          if (key is String && parsed != null) _profiles[key] = parsed;
        });
      }
    } catch (_) {
      // Sin almacenamiento: la app funciona en memoria.
    }
    notifyListeners();
  }

  // --- Sesión ---------------------------------------------------------------

  /// API: `POST /api/app/login` → token + perfil. Hoy acepta cualquier código
  /// y lo marca como sesión de demostración.
  Future<AccountSession> signIn({required String code, String? name}) async {
    final session = AccountSession(
      code: code.trim().toUpperCase(),
      displayName: (name ?? '').trim().isEmpty ? code.trim().toUpperCase() : name!.trim(),
    );
    _session = session;
    _welcomeSeen = true;
    await _write((prefs) async {
      await prefs.setString(sessionKey, jsonEncode(session.toJson()));
      return prefs.setBool(welcomeKey, true);
    });
    notifyListeners();
    return session;
  }

  /// Sesión con Gmail. API: `POST /api/app/login/google` con el id_token
  /// para vincular las inscripciones del jugador a su correo.
  Future<AccountSession> signInWithGoogle({
    required String email,
    required String name,
    String? photoUrl,
  }) async {
    final session = AccountSession(
      code: email.toLowerCase(),
      displayName: name,
      email: email.toLowerCase(),
      photoUrl: photoUrl,
      demo: true,
    );
    _session = session;
    _welcomeSeen = true;
    await _write((prefs) async {
      await prefs.setString(sessionKey, jsonEncode(session.toJson()));
      return prefs.setBool(welcomeKey, true);
    });
    notifyListeners();
    return session;
  }

  Future<void> signOut() async {
    _session = null;
    await _write((prefs) => prefs.remove(sessionKey));
    notifyListeners();
  }

  // --- Perfil de juego -------------------------------------------------------

  /// API: `PUT /api/app/perfil { id_juego, apodo, canton, telefono }`.
  Future<void> saveProfile(PlayerProfile profile) async {
    final session = _session;
    if (session == null) return;
    final previous = _profiles[session.key];
    final gameId = profile.gameId.replaceAll(RegExp(r'[^0-9]'), '');
    _profiles[session.key] = PlayerProfile(
      gameId: gameId,
      nickname: profile.nickname.trim(),
      canton: profile.canton.trim(),
      phone: profile.phone.trim(),
      linkedAt: gameId.isEmpty ? null : (previous?.gameId == gameId ? previous?.linkedAt : null) ?? DateTime.now(),
    );
    await _persistProfiles();
    notifyListeners();
  }

  Future<void> unlinkGame() async {
    final session = _session;
    if (session == null) return;
    _profiles.remove(session.key);
    await _persistProfiles();
    notifyListeners();
  }

  Future<void> _persistProfiles() => _write((prefs) => prefs.setString(
        profilesKey,
        jsonEncode({for (final e in _profiles.entries) e.key: e.value.toJson()}),
      ));

  /// Borra del teléfono todo lo de la cuenta: perfil, inscripciones locales,
  /// chat y avisos leídos. También cierra la sesión.
  Future<void> clearLocalData() async {
    final session = _session;
    if (session != null) _profiles.remove(session.key);
    _registrations.clear();
    _chat.clear();
    _readNotices.clear();
    _session = null;
    await _write((prefs) async {
      await prefs.remove(sessionKey);
      await prefs.remove(registrationsKey);
      await prefs.remove(chatKey);
      await prefs.remove(readNoticesKey);
      return prefs.setString(
        profilesKey,
        jsonEncode({for (final e in _profiles.entries) e.key: e.value.toJson()}),
      );
    });
    notifyListeners();
  }

  Future<void> markWelcomeSeen() async {
    if (_welcomeSeen) return;
    _welcomeSeen = true;
    await _write((prefs) => prefs.setBool(welcomeKey, true));
    notifyListeners();
  }

  // --- Inscripciones --------------------------------------------------------

  /// API: `POST /api/app/inscripciones`. Se guarda localmente como «Enviada»
  /// hasta que exista el endpoint.
  Future<Registration> submitRegistration(Registration draft) async {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final code = 'RF-${now.year}-L${two(now.month)}${two(now.day)}${two(now.hour)}${two(now.minute)}';
    final registration = Registration(
      code: code,
      team: draft.team,
      eventId: draft.eventId,
      eventName: draft.eventName,
      captainPhone: draft.captainPhone,
      canton: draft.canton,
      stage: RegistrationStage.submitted,
      members: draft.members,
      local: true,
      history: [
        StageLog(
          stage: RegistrationStage.submitted,
          rawDate: '${two(now.day)}/${two(now.month)} · ${two(now.hour)}:${two(now.minute)}',
          note: 'Guardada en el teléfono. Se enviará al conectar la API.',
        ),
      ],
    );
    _registrations.insert(0, registration);
    await _persistRegistrations();
    notifyListeners();
    return registration;
  }

  Future<void> removeLocalRegistration(String code) async {
    _registrations.removeWhere((r) => r.code == code);
    await _persistRegistrations();
    notifyListeners();
  }

  Future<void> _persistRegistrations() => _write((prefs) => prefs.setString(
        registrationsKey,
        jsonEncode(_registrations.map((r) => r.toJson()).toList()),
      ));

  // --- Notificaciones -------------------------------------------------------

  bool isNoticeRead(String id) => _readNotices.contains(id);

  Future<void> markNoticesRead(Iterable<String> ids) async {
    final before = _readNotices.length;
    _readNotices.addAll(ids);
    if (_readNotices.length == before) return;
    await _write((prefs) => prefs.setStringList(readNoticesKey, _readNotices.toList()..sort()));
    notifyListeners();
  }

  // --- Soporte ---------------------------------------------------------------

  /// API: `POST /api/app/soporte/mensajes` y escucha de respuestas (FCM o
  /// sondeo cada pocos minutos). Hoy responde un mensaje automático.
  Future<void> sendSupportMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    _chat.add(ChatMessage(text: clean, fromUser: true, at: DateTime.now()));
    await _persistChat();
    notifyListeners();
  }

  Future<void> addSupportReply(String text, {bool automatic = true}) async {
    _chat.add(ChatMessage(text: text, fromUser: false, at: DateTime.now(), automatic: automatic));
    await _persistChat();
    notifyListeners();
  }

  Future<void> clearChat() async {
    _chat.clear();
    await _persistChat();
    notifyListeners();
  }

  Future<void> _persistChat() {
    // Se guardan como máximo los últimos 200 mensajes.
    final recent = _chat.length > 200 ? _chat.sublist(_chat.length - 200) : _chat;
    return _write((prefs) => prefs.setString(
          chatKey,
          jsonEncode(recent.map((m) => m.toJson()).toList()),
        ));
  }

  // --- Utilidades -----------------------------------------------------------

  Future<void> _write(Future<Object?> Function(SharedPreferences prefs) action) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await action(_prefs!);
    } catch (_) {
      // Se conserva en memoria durante la sesión.
    }
  }

  static Object? _decode(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      return jsonDecode(payload);
    } catch (_) {
      return null;
    }
  }

  static List<Object?> _decodeList(String? payload) {
    final decoded = _decode(payload);
    return decoded is List ? decoded : const [];
  }
}
