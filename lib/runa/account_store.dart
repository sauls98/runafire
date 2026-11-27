import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'token_vault.dart';

/// Sesión del jugador en el teléfono.
class AccountSession {
  const AccountSession({
    required this.code,
    required this.displayName,
    this.demo = true,
    this.email = '',
    this.photoUrl,
    this.apiToken = '',
  });

  /// Token Bearer de la API de Runa Fire (vacío = sesión solo en el teléfono).
  final String apiToken;

  bool get connected => apiToken.isNotEmpty;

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

  AccountSession copyWith({String? displayName, String? apiToken}) => AccountSession(
        code: code,
        displayName: displayName ?? this.displayName,
        demo: demo,
        email: email,
        photoUrl: photoUrl,
        apiToken: apiToken ?? this.apiToken,
      );

  Map<String, Object?> toJson() => {
        'codigo': code,
        'nombre': displayName,
        'demo': demo,
        'correo': email,
        if (photoUrl != null) 'foto': photoUrl,
        if (apiToken.isNotEmpty) 'token': apiToken,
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
      apiToken: raw['token'] is String ? raw['token'] as String : '',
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
  AccountStore({SharedPreferences? preferences, TokenVault? vault})
      : _prefs = preferences,
        _vault = vault ?? TokenVault();

  static const sessionKey = 'runa.account.session';
  static const registrationsKey = 'runa.account.registrations';
  static const readNoticesKey = 'runa.account.notices.read';
  static const chatKey = 'runa.account.support.chat';
  static const welcomeKey = 'runa.account.welcome.seen';
  static const profilesKey = 'runa.account.profiles';
  static const remoteRegistrationsKey = 'runa.account.registrations.remote';
  static const customNamesKey = 'runa.account.names';

  SharedPreferences? _prefs;
  final TokenVault _vault;

  /// Nombre elegido por el jugador para cada cuenta (no se pisa con el de Gmail).
  final Map<String, String> _customNames = {};
  AccountSession? _session;
  final List<Registration> _registrations = [];
  final Set<String> _readNotices = <String>{};
  final List<ChatMessage> _chat = [];
  bool _welcomeSeen = false;
  final Map<String, PlayerProfile> _profiles = {};
  final List<Registration> _remote = [];

  AccountSession? get session => _session;

  /// Inscripciones de la cuenta según el servidor (última copia guardada en el teléfono).
  List<Registration> get remoteRegistrations => List.unmodifiable(_remote);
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
      final names = _decode(prefs.getString(customNamesKey));
      _customNames.clear();
      if (names is Map) {
        names.forEach((k, v) {
          if (k is String && v is String && v.trim().isNotEmpty) _customNames[k] = v.trim();
        });
      }
      _session = AccountSession.tryParse(_decode(prefs.getString(sessionKey)));
      if (_session != null) {
        if (_session!.apiToken.isEmpty) {
          // El token vive en el almacenamiento cifrado.
          final token = await _readVault();
          if (token != null && token.isNotEmpty) _session = _session!.copyWith(apiToken: token);
        } else {
          // Sesión de una versión anterior con el token en texto plano: se migra.
          await _persistSession(_session!, prefs);
        }
      }
      // Las sesiones sin validar en el servidor (cuenta de prueba o solo en el
      // teléfono, de versiones anteriores) ya no son válidas: se pide ingresar de nuevo.
      if (_session != null && !_session!.connected) {
        _session = null;
        await prefs.remove(sessionKey);
      }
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
      _remote
        ..clear()
        ..addAll(_decodeList(prefs.getString(remoteRegistrationsKey))
            .map(Registration.tryParse)
            .whereType<Registration>());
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

  /// Sesión con Gmail. API: `POST /api/app/login/google` con el id_token
  /// para vincular las inscripciones del jugador a su correo.
  Future<AccountSession> signInWithGoogle({
    required String email,
    required String name,
    String? photoUrl,
    required String apiToken,
  }) async {
    assert(apiToken.isNotEmpty, 'La sesión debe estar validada por la API.');
    final custom = _customNames[email.toLowerCase()];
    final session = AccountSession(
      code: email.toLowerCase(),
      displayName: custom ?? name,
      email: email.toLowerCase(),
      photoUrl: photoUrl,
      demo: apiToken.isEmpty,
      apiToken: apiToken,
    );
    _session = session;
    _welcomeSeen = true;
    await _write((prefs) async {
      await _persistSession(session, prefs);
      return prefs.setBool(welcomeKey, true);
    });
    notifyListeners();
    return session;
  }

  /// `true` si el jugador cambió el nombre que vino de Gmail.
  bool get hasCustomName => _session != null && _customNames.containsKey(_session!.key);

  /// Cambia el nombre que se muestra en la app. Vacío = volver al de la cuenta.
  Future<void> renameDisplay(String name, {String? fallback}) async {
    final session = _session;
    if (session == null) return;
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      _customNames.remove(session.key);
      if (fallback != null && fallback.trim().isNotEmpty) _session = session.copyWith(displayName: fallback.trim());
    } else {
      _customNames[session.key] = clean;
      _session = session.copyWith(displayName: clean);
    }
    await _write((prefs) async {
      await prefs.setString(customNamesKey, jsonEncode(_customNames));
      return _persistSession(_session!, prefs);
    });
    notifyListeners();
  }

  /// Guarda la sesión: el token va cifrado y el resto en `SharedPreferences`.
  /// Si el cifrado no está disponible, se conserva el token como antes.
  Future<bool> _persistSession(AccountSession session, SharedPreferences prefs) async {
    var json = session.toJson();
    if (session.apiToken.isNotEmpty) {
      try {
        await _vault.write(session.apiToken);
        json = Map.of(json)..remove('token');
      } catch (_) {
        // Sin almacenamiento cifrado: se guarda junto a la sesión.
      }
    }
    return prefs.setString(sessionKey, jsonEncode(json));
  }

  Future<String?> _readVault() async {
    try {
      return await _vault.read();
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearVault() async {
    try {
      await _vault.clear();
    } catch (_) {}
  }

  Future<void> signOut() async {
    _session = null;
    _remote.clear();
    await _clearVault();
    await _write((prefs) async {
      await prefs.remove(remoteRegistrationsKey);
      return prefs.remove(sessionKey);
    });
    notifyListeners();
  }

  /// Guarda las inscripciones que el servidor tiene vinculadas a la cuenta.
  Future<void> setRemoteRegistrations(List<Registration> registrations) async {
    _remote
      ..clear()
      ..addAll(registrations);
    await _write((prefs) => prefs.setString(
          remoteRegistrationsKey,
          jsonEncode(_remote.map((r) => r.toJson()).toList()),
        ));
    notifyListeners();
  }

  /// Completa el perfil con lo que el servidor tiene guardado, sin pisar lo escrito en el teléfono.
  Future<void> mergeServerProfile(Map<String, Object?> data) async {
    final session = _session;
    if (session == null) return;
    String text(Object? v) => v == null ? '' : v.toString();
    final current = _profiles[session.key];
    final gameId = text(data['id_juego']);
    if (current != null && current.linked) return;
    if (gameId.isEmpty) return;
    _profiles[session.key] = PlayerProfile(
      gameId: gameId,
      nickname: text(data['apodo']),
      canton: text(data['canton']),
      phone: text(data['telefono']),
      linkedAt: DateTime.now(),
    );
    await _persistProfiles();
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
    _remote.clear();
    _chat.clear();
    _readNotices.clear();
    _session = null;
    await _clearVault();
    await _write((prefs) async {
      await prefs.remove(sessionKey);
      await prefs.remove(remoteRegistrationsKey);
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

  /// Sin sesión el chat queda en el teléfono; con sesión se sincroniza con el servidor (`/yo/mensajes`).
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

  /// Reemplaza el chat por la conversación guardada en el servidor.
  Future<void> replaceChat(List<ChatMessage> messages) async {
    _chat
      ..clear()
      ..addAll(messages);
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
