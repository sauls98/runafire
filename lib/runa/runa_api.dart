import 'dart:async';
import 'dart:convert';
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:http/http.dart' as http;

import 'models.dart';
import 'platform_models.dart';
import 'social_models.dart';
import 'squad_models.dart';

export 'social_models.dart';
export 'squad_models.dart';

/// Conexión con la API de RUNA FIRE (`/api/app/v1`, documentada en /app del portal).
///
/// Se puede cambiar al compilar:
/// `--dart-define=RUNA_API_URL=https://…/api/app/v1 --dart-define=RUNA_APP_KEY=…`
/// La clave identifica a la app (va dentro del APK, no es secreta); la identidad
/// del jugador es el token Bearer que entrega el servidor al iniciar sesión.
class RunaApiConfig {
  static const baseUrl = String.fromEnvironment(
    'RUNA_API_URL',
    defaultValue: 'https://runafire2026.com/api/app/v1',
  );

  static const appKey = String.fromEnvironment(
    'RUNA_APP_KEY',
    defaultValue: 'rfapp_RC066UG92kmJTak8GOAvW-DJhAjR2uWL',
  );

  /// Client ID **web** de Google: hace que Google Sign-In entregue el id_token que valida el servidor.
  static const googleServerClientId = String.fromEnvironment(
    'RUNA_GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '39633429868-lvf68a1a48oragcq734ha544eic41m3h.apps.googleusercontent.com',
  );
}

class RunaApiException implements Exception {
  const RunaApiException(this.message, {this.code, this.status});

  final String message;
  final String? code;
  final int? status;

  bool get unauthorized => status == 401;

  @override
  String toString() => message;
}

/// Versión del contenido publicada por /estado.
class SyncStatus {
  const SyncStatus({required this.version, required this.pollEvery, this.minAppVersion = '', this.appUrl = ''});

  final String version;
  final Duration pollEvery;

  /// Versión mínima de la app que acepta el servidor (vacío = cualquiera) y enlace para actualizar.
  final String minAppVersion;
  final String appUrl;
}

class ApiLogin {
  const ApiLogin({required this.token, required this.profile});

  final String token;
  final Map<String, Object?> profile;
}

class RunaApi {
  RunaApi({http.Client? client, String? baseUrl, String? appKey})
      : _client = client ?? http.Client(),
        baseUrl = (baseUrl ?? RunaApiConfig.baseUrl).replaceAll(RegExp(r'/+$'), ''),
        appKey = appKey ?? RunaApiConfig.appKey;

  final http.Client _client;
  final String baseUrl;
  final String appKey;

  bool get enabled => baseUrl.isNotEmpty;

  Uri uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> headers({String? token, Map<String, String> extra = const {}}) => {
        'Accept': 'application/json',
        if (appKey.isNotEmpty) 'X-Runa-App-Key': appKey,
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        ...extra,
      };

  Future<SyncStatus> status() async {
    final data = await _json('GET', '/estado');
    final seconds = (data['consultar_cada'] as num?)?.toInt() ?? 2;
    final app = _map(data['app']);
    return SyncStatus(
      version: (data['version'] ?? '').toString(),
      pollEvery: Duration(seconds: seconds.clamp(2, 600)),
      // Cada plataforma tiene su versión mínima (Apple y Google aprueban en días distintos); «version_minima» es la común.
      minAppVersion: () {
        final own = (app[defaultTargetPlatform == TargetPlatform.iOS ? 'version_minima_ios' : 'version_minima_android'] ?? '').toString();
        return own.isNotEmpty ? own : (app['version_minima'] ?? '').toString();
      }(),
      // Cada teléfono abre su tienda; «enlace» es el de Android (servidores anteriores).
      appUrl: () {
        final ios = (app['enlace_ios'] ?? '').toString();
        final android = (app['enlace_android'] ?? app['enlace'] ?? '').toString();
        return defaultTargetPlatform == TargetPlatform.iOS ? (ios.isNotEmpty ? ios : android) : android;
      }(),
    );
  }

  Future<ApiLogin> loginWithGoogle(String idToken, {String device = 'app'}) async {
    final data = await _json('POST', '/auth/google', body: {'id_token': idToken, 'dispositivo': device});
    final token = (data['token'] ?? '').toString();
    if (token.isEmpty) throw const RunaApiException('El servidor no entregó la sesión.');
    return ApiLogin(token: token, profile: _map(data['jugador']));
  }

  /// «Iniciar sesión con Apple»: devuelve la sesión y el correo/nombre de la cuenta en el servidor.
  Future<({ApiLogin login, String email, String name})> loginWithApple(String identityToken, {String name = '', String email = '', String device = 'app-ios'}) async {
    final data = await _json('POST', '/auth/apple', body: {
      'identity_token': identityToken,
      if (name.isNotEmpty) 'nombre': name,
      if (email.isNotEmpty) 'correo': email,
      'dispositivo': device,
    });
    final token = (data['token'] ?? '').toString();
    if (token.isEmpty) throw const RunaApiException('El servidor no entregó la sesión.');
    final account = _map(data['cuenta']);
    return (login: ApiLogin(token: token, profile: _map(data['jugador'])), email: (account['correo'] ?? email).toString(), name: (account['nombre'] ?? name).toString());
  }

  Future<void> logout(String token) async {
    try {
      await _json('POST', '/auth/salir', token: token);
    } catch (_) {
      // Sin conexión: el token vence solo.
    }
  }

  /// Perfil y inscripciones vinculadas del jugador.
  Future<Map<String, Object?>> me(String token) => _json('GET', '/yo', token: token);

  Future<Map<String, Object?>> updateProfile(
    String token, {
    String? gameId,
    String? nickname,
    String? canton,
    String? phone,
  }) =>
      _json('PUT', '/yo/perfil', token: token, body: {
        'id_juego': (gameId ?? '').isEmpty ? null : gameId,
        'apodo': (nickname ?? '').isEmpty ? null : nickname,
        'canton': (canton ?? '').isEmpty ? null : canton,
        'telefono': (phone ?? '').isEmpty ? null : phone,
      });

  /// Cambia solo el nombre que ven los demás jugadores (no toca el ID de juego ni otros datos).
  Future<Map<String, Object?>> updateNickname(String token, String nickname) =>
      _json('PUT', '/yo/perfil', token: token, body: {'apodo': nickname.trim().isEmpty ? null : nickname.trim()});

  /// Vincula las escuadras donde el jugador es capitán (ID de Free Fire + cédula).
  Future<List<Registration>> linkCaptain(String token, {required String gameId, required String cedula}) async {
    final data = await _json('POST', '/yo/inscripciones/vincular', token: token, body: {'id_juego': gameId, 'cedula': cedula});
    return registrationsFrom(data['inscripciones']);
  }

  /// Datos personales para inscribir (se guardan cifrados en el servidor; solo los ve el propio jugador).
  Future<Map<String, Object?>> updatePersonalData(
    String token, {
    required String firstNames,
    required String lastNames,
    required String cedula,
    required String birthDate,
  }) =>
      _json('PUT', '/yo/perfil', token: token, body: {
        'nombres': firstNames,
        'apellidos': lastNames,
        'cedula': cedula,
        'fecha_nacimiento': birthDate,
      });

  // --- Descubrir (tipo Tinder) y fotos del perfil social ---------------------------

  Future<DiscoverPrefs> discoverPrefs(String token) async => DiscoverPrefs.from((await _json('GET', '/yo/descubrir/preferencias', token: token))['preferencias']);

  Future<DiscoverPrefs> saveDiscoverPrefs(String token, DiscoverPrefs prefs) async =>
      DiscoverPrefs.from((await _json('PUT', '/yo/descubrir/preferencias', token: token, body: prefs.toJson()))['preferencias']);

  /// Ubicación aproximada para «cerca de ti» (el servidor la redondea a ~1 km y nunca la muestra).
  Future<void> shareApproxLocation(String token, double latitude, double longitude) =>
      _json('PUT', '/yo/ubicacion', token: token, body: {'latitude': latitude, 'longitude': longitude});

  Future<void> forgetLocation(String token) => _json('DELETE', '/yo/ubicacion', token: token);

  /// «Busco escuadra ya» por 2 horas.
  Future<bool> setLookingNow(String token, bool active) async => (await _json('POST', '/yo/busco-escuadra-ya', token: token, body: {'activo': active}))['activo'] == true;

  Future<List<DiscoverCard>> squadSuggestions(String token) async {
    final list = (await _json('GET', '/escuadras/sugeridos', token: token))['jugadores'];
    return list is List ? [for (final m in list.whereType<Map>()) DiscoverCard.fromJson(m.cast<String, Object?>())] : const [];
  }

  // --- Seguridad: bloquear, reportar y borrar la cuenta ---------------------------

  Future<String> blockPlayer(String token, int playerId) async => ((await _json('POST', '/jugadores/$playerId/bloquear', token: token))['message'] ?? 'Bloqueado.').toString();

  Future<void> unblockPlayer(String token, int playerId) => _json('DELETE', '/jugadores/$playerId/bloquear', token: token);

  Future<List<BlockedPlayer>> blockedPlayers(String token) async {
    final list = (await _json('GET', '/yo/bloqueados', token: token))['bloqueados'];
    return list is List
        ? [for (final m in list.whereType<Map>()) BlockedPlayer(id: (m['id'] as num?)?.toInt() ?? 0, nickname: (m['apodo'] ?? '').toString(), photo: m['foto'] is String ? m['foto'] as String : null)]
        : const [];
  }

  Future<String> reportPlayer(String token, int playerId, {required String reason, String details = '', bool block = false}) async =>
      ((await _json('POST', '/jugadores/$playerId/reportar', token: token, body: {'motivo': reason, 'detalle': details, 'bloquear': block}))['message'] ?? 'Reporte enviado.').toString();

  /// Borra la cuenta de la app (requisito de Google Play).
  Future<void> deleteAccount(String token) => _json('DELETE', '/yo/cuenta', token: token, body: {'confirmar': 'ELIMINAR'});

  Future<List<DiscoverCard>> discover(String token) async {
    final list = (await _json('GET', '/descubrir', token: token))['jugadores'];
    return list is List ? [for (final m in list.whereType<Map>()) DiscoverCard.fromJson(m.cast<String, Object?>())] : const [];
  }

  /// «Me interesa» (true) o pasar (false). Devuelve true si hubo match (los dos se eligieron: ya son amigos).
  Future<bool> swipe(String token, int playerId, {required bool interested, bool superLike = false}) async =>
      (await _json('POST', '/descubrir/$playerId', token: token, body: {'me_interesa': interested, if (superLike) 'super': true}))['match'] == true;

  /// Deshace el último deslizamiento (si no hubo match). Devuelve el id del jugador para volver a mostrarlo.
  Future<int> undoSwipe(String token) async {
    final raw = (await _json('POST', '/descubrir/deshacer', token: token))['jugador_id'];
    return raw is num ? raw.toInt() : 0;
  }

  /// Match en modo citas (solo mayores de 18 que lo activaron).
  Future<List<DiscoverCard>> discoverDating(String token) async {
    final list = (await _json('GET', '/descubrir?modo=citas', token: token))['jugadores'];
    return list is List ? [for (final m in list.whereType<Map>()) DiscoverCard.fromJson(m.cast<String, Object?>())] : const [];
  }

  // --- Centro competitivo ---

  Future<List<RoomInfo>> myRoom(String token) async => RoomInfo.listFrom((await _json('GET', '/yo/sala', token: token))['salas']);

  Future<MatchHistory> myHistory(String token) async => MatchHistory.fromJson(await _json('GET', '/yo/historial', token: token));

  // --- RUNA XP ---

  Future<XpInfo> myXp(String token) async => XpInfo.fromJson(await _json('GET', '/yo/xp', token: token));

  Future<List<RankingEntry>> ranking(String token, {String? canton}) async {
    final path = canton == null || canton.isEmpty ? '/ranking' : '/ranking?canton=${Uri.encodeQueryComponent(canton)}';
    final list = (await _json('GET', path, token: token))['jugadores'];
    return list is List ? [for (final m in list.whereType<Map>()) RankingEntry.fromJson(m.cast<String, Object?>())] : const [];
  }

  // --- Comunidad: muro, historias, comentarios y chat de escuadra ---

  /// Inicio tipo TikTok: «Para ti» (lo más gustado y reciente) o «Amigos» (amigos y escuadra).
  Future<List<Post>> feed(String token, {bool friends = false, int page = 1}) async =>
      Post.listFrom((await _json('GET', '/comunidad/publicaciones?pagina=$page${friends ? '&modo=amigos' : ''}', token: token))['publicaciones']);

  Future<List<Post>> playerPosts(String token, int playerId) async => Post.listFrom((await _json('GET', '/jugadores/$playerId/publicaciones', token: token))['publicaciones']);

  Future<List<Post>> myPosts(String token) async => Post.listFrom((await _json('GET', '/comunidad/mias', token: token))['publicaciones']);

  /// Amigos de un jugador: (total, en común, lista).
  Future<(int, int, List<FriendCard>)> playerFriends(String token, int playerId) async {
    final raw = await _json('GET', '/jugadores/$playerId/amigos', token: token);
    final list = raw['amigos'];
    return (
      raw['total'] is num ? (raw['total'] as num).toInt() : 0,
      raw['en_comun'] is num ? (raw['en_comun'] as num).toInt() : 0,
      list is List ? [for (final m in list.whereType<Map>()) FriendCard.fromJson(m.cast<String, Object?>())] : <FriendCard>[],
    );
  }

  Future<List<ReactionEntry>> postReactions(String token, int postId) async =>
      ReactionEntry.listFrom((await _json('GET', '/comunidad/publicaciones/$postId/reacciones', token: token))['reacciones']);

  Future<List<ReactionEntry>> galleryReactionsWho(String token, int photoId) async =>
      ReactionEntry.listFrom((await _json('GET', '/galeria/$photoId/reacciones', token: token))['reacciones']);

  // Retos
  Future<(List<Challenge>, List<Challenge>)> challenges(String token) async {
    final raw = await _json('GET', '/retos', token: token);
    return (Challenge.listFrom(raw['activos']), Challenge.listFrom(raw['cerrados']));
  }

  Future<List<ChallengeEntry>> challengeRanking(String token, int challengeId) async =>
      ChallengeEntry.listFrom((await _json('GET', '/retos/$challengeId', token: token))['ranking']);

  // Chats
  Future<ChatInbox> chats(String token) async => ChatInbox.fromJson(await _json('GET', '/chats', token: token));

  Future<String> respondMessageRequest(String token, int requestId, {required bool accept}) async =>
      ((await _json('POST', '/chats/solicitudes/$requestId/responder', token: token, body: {'aceptar': accept}))['message'] ?? '').toString();

  // Historias
  Future<void> markStoryViewed(String token, int storyId) => _json('POST', '/comunidad/historias/$storyId/visto', token: token);

  Future<void> reactToStory(String token, int storyId, String type) => _json('POST', '/comunidad/historias/$storyId/reaccion', token: token, body: {'tipo': type});

  Future<void> replyToStory(String token, int storyId, String text) => _json('POST', '/comunidad/historias/$storyId/responder', token: token, body: {'texto': text});

  Future<List<ReactionEntry>> storyViewers(String token, int storyId) async =>
      ReactionEntry.listFrom((await _json('GET', '/comunidad/historias/$storyId/vistas', token: token))['vistas']);

  Future<List<Promo>> promos(String token) async => Promo.listFrom((await _json('GET', '/promos', token: token))['promos']);

  Future<void> promoClick(String token, int promoId) => _json('POST', '/promos/$promoId/clic', token: token);

  Future<List<MusicTrack>> music(String token) async => MusicTrack.listFrom((await _json('GET', '/musica', token: token))['canciones']);

  /// Sube un clip por partes de 8 MB (Cloudflare corta en 100 MB). Devuelve el id de la subida.
  Future<String> uploadClip(String token, Uint8List bytes, {void Function(double)? onProgress}) async {
    const size = 8 * 1024 * 1024;
    final id = _uuid();
    final total = (bytes.length / size).ceil().clamp(1, 60);
    for (var i = 0; i < total; i++) {
      final chunk = bytes.sublist(i * size, ((i + 1) * size).clamp(0, bytes.length));
      final request = http.MultipartRequest('POST', uri('/comunidad/clips/partes'))
        ..headers.addAll(headers(token: token))
        ..fields.addAll({'subida': id, 'parte': '$i', 'total': '$total'})
        ..files.add(http.MultipartFile.fromBytes('archivo', chunk, filename: 'parte$i.bin'));
      await _send(request, timeout: const Duration(seconds: 120));
      onProgress?.call((i + 1) / total);
    }
    return id;
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  Future<List<StoryGroup>> stories(String token) async {
    final list = (await _json('GET', '/comunidad/historias', token: token))['historias'];
    return list is List ? [for (final m in list.whereType<Map>()) StoryGroup.fromJson(m.cast<String, Object?>())] : const [];
  }

  Future<String> createPost(String token, {String text = '', Uint8List? photo, bool story = false, String? clipUpload, int? challengeId, int? musicId, int musicStart = 0, List<String> poll = const []}) async {
    final options = [for (final o in poll) if (o.trim().isNotEmpty) o.trim()];
    final fields = <String, String>{
      for (var i = 0; i < options.length; i++) 'encuesta[$i]': options[i],
      if (text.trim().isNotEmpty) 'texto': text.trim(),
      if (story) 'historia': '1',
      if (clipUpload != null) 'video_subida': clipUpload,
      if (challengeId != null) 'reto_id': '$challengeId',
      if (musicId != null) 'musica_id': '$musicId',
      if (musicId != null) 'musica_inicio': '$musicStart',
    };
    final raw = photo == null
        ? await _json('POST', '/comunidad/publicaciones', token: token, body: {
            for (final e in fields.entries)
              if (!e.key.startsWith('encuesta[')) e.key: e.value,
            if (options.isNotEmpty) 'encuesta': options,
          })
        : await _upload('/comunidad/publicaciones', token: token, field: 'foto', bytes: photo, filename: 'publicacion.jpg', fields: fields);
    return (raw['message'] ?? 'Publicado.').toString();
  }

  Future<void> deletePost(String token, int postId) => _json('DELETE', '/comunidad/publicaciones/$postId', token: token);

  /// Reacciona (🔥 😂 😮 👑); repetir la misma la quita. Devuelve (mi reacción, total, por tipo).
  Future<(String?, int, Map<String, int>)> reactPost(String token, int postId, {String type = 'fuego'}) async {
    final raw = await _json('POST', '/comunidad/publicaciones/$postId/me-gusta', token: token, body: {'tipo': type});
    final total = raw['total'];
    final counts = raw['reacciones'] is Map ? (raw['reacciones'] as Map).map((k, v) => MapEntry(k.toString(), v is num ? v.toInt() : 0)) : <String, int>{};
    return (raw['mi_reaccion'] as String?, total is num ? total.toInt() : 0, counts);
  }

  Future<List<PostComment>> postComments(String token, int postId) async {
    final list = (await _json('GET', '/comunidad/publicaciones/$postId/comentarios', token: token))['comentarios'];
    return list is List ? [for (final m in list.whereType<Map>()) PostComment.fromJson(m.cast<String, Object?>())] : const [];
  }

  Future<PostComment> commentPost(String token, int postId, String text, {int? replyTo}) async {
    final raw = (await _json('POST', '/comunidad/publicaciones/$postId/comentarios', token: token, body: {'texto': text, if (replyTo != null) 'responde_a': replyTo}))['comentario'];
    return PostComment.fromJson(raw is Map ? raw.cast<String, Object?>() : const {});
  }

  /// «Me gusta» en un comentario (alterna). Devuelve (me gusta, total).
  /// Edita el texto de un comentario propio.
  Future<PostComment> editComment(String token, int commentId, String text) async =>
      PostComment.fromJson(_map((await _json('PATCH', '/comunidad/comentarios/$commentId', token: token, body: {'texto': text}))['comentario']));

  /// Borra un comentario propio (o cualquiera de una publicación propia); sus respuestas se borran con él.
  Future<void> deleteComment(String token, int commentId) => _json('DELETE', '/comunidad/comentarios/$commentId', token: token);

  /// Edita el texto de una publicación propia.
  Future<void> editPost(String token, int postId, String text) => _json('PATCH', '/comunidad/publicaciones/$postId', token: token, body: {'texto': text});

  Future<(bool, int)> likeComment(String token, int commentId) async {
    final raw = await _json('POST', '/comunidad/comentarios/$commentId/me-gusta', token: token);
    final total = raw['total'];
    return (raw['me_gusta'] == true, total is num ? total.toInt() : 0);
  }

  /// Guardar / quitar de guardados (alterna). Devuelve si quedó guardada.
  Future<bool> toggleSavePost(String token, int postId) async =>
      (await _json('POST', '/comunidad/publicaciones/$postId/guardar', token: token))['guardada'] == true;

  Future<List<Post>> savedPosts(String token) async => Post.listFrom((await _json('GET', '/comunidad/guardados', token: token))['publicaciones']);

  Future<Trending> trending(String token) async => Trending.fromJson(await _json('GET', '/comunidad/tendencias', token: token));

  Future<List<Post>> hashtagPosts(String token, String tag) async =>
      Post.listFrom((await _json('GET', '/comunidad/etiquetas/${Uri.encodeComponent(tag.replaceFirst('#', ''))}', token: token))['publicaciones']);

  /// Vota en la encuesta de una publicación (se puede cambiar el voto).
  Future<PostPoll> votePoll(String token, int postId, int option) async {
    final raw = (await _json('POST', '/comunidad/publicaciones/$postId/votar', token: token, body: {'opcion': option}))['encuesta'];
    return PostPoll.fromJson(raw is Map ? raw.cast<String, Object?>() : const {});
  }

  /// Avisa que estoy escribiendo (dura unos segundos en el servidor).
  Future<void> sendTyping(String token, int playerId) => _json('POST', '/amigos/$playerId/escribiendo', token: token);

  Future<String> reportPost(String token, int postId) async =>
      ((await _json('POST', '/comunidad/publicaciones/$postId/reportar', token: token))['message'] ?? 'Reportado.').toString();

  Future<List<SquadChatMessage>> squadChat(String token, int squadId, {int after = 0}) async {
    final list = (await _json('GET', after > 0 ? '/escuadras/$squadId/chat?despues=$after' : '/escuadras/$squadId/chat', token: token))['mensajes'];
    return list is List ? [for (final m in list.whereType<Map>()) SquadChatMessage.fromJson(m.cast<String, Object?>())] : const [];
  }

  Future<void> sendSquadMessage(String token, int squadId, String text) => _json('POST', '/escuadras/$squadId/chat', token: token, body: {'texto': text});

  /// «Mi perfil social»: lo configurado, mis fotos y las opciones para elegir.
  Future<MySocialProfile> mySocialProfile(String token) async => MySocialProfile.fromJson(await _json('GET', '/yo/perfil-social', token: token));

  Future<SocialProfile> updateSocialProfile(String token, SocialProfile profile) async =>
      SocialProfile.from((await _json('PUT', '/yo/perfil-social', token: token, body: profile.toJson()))['perfil']);

  Future<List<ProfilePhoto>> myProfilePhotos(String token) async =>
      ProfilePhoto.listFrom((await _json('GET', '/yo/fotos-perfil', token: token))['fotos']);

  Future<List<ProfilePhoto>> uploadProfilePhoto(String token, Uint8List bytes, {String filename = 'foto.jpg'}) async =>
      ProfilePhoto.listFrom((await _upload('/yo/fotos-perfil', token: token, field: 'foto', bytes: bytes, filename: filename))['fotos']);

  Future<List<ProfilePhoto>> deleteProfilePhoto(String token, int photoId) async =>
      ProfilePhoto.listFrom((await _json('DELETE', '/yo/fotos-perfil/$photoId', token: token))['fotos']);

  /// Reaccionar a una foto del perfil de un amigo (o quitar la reacción con `type` null).
  Future<ProfilePhoto> reactToProfilePhoto(String token, int photoId, String? type) async =>
      ProfilePhoto.fromJson(await _json('POST', '/fotos-perfil/$photoId/reaccion', token: token, body: {'tipo': type}));

  // --- Mini red social: amigos, perfiles, mensajes, notificaciones y reacciones ---

  Future<FriendsOverview> friends(String token) async => FriendsOverview.fromJson(await _json('GET', '/amigos', token: token));

  Future<String> sendFriendRequest(String token, int playerId) async =>
      ((await _json('POST', '/amigos/solicitud', token: token, body: {'jugador_id': playerId}))['message'] ?? 'Solicitud enviada.').toString();

  Future<String> respondFriendRequest(String token, int requestId, {required bool accept}) async =>
      ((await _json('POST', '/amigos/solicitud/$requestId/responder', token: token, body: {'aceptar': accept}))['message'] ?? '').toString();

  /// Quitar a un amigo o cancelar una solicitud.
  Future<void> removeFriend(String token, int playerId) => _json('DELETE', '/amigos/$playerId', token: token);

  Future<PublicPlayerProfile> playerProfile(String token, int playerId) async {
    final data = await _json('GET', '/jugadores/$playerId/perfil', token: token);
    return PublicPlayerProfile.fromJson(_map(data['jugador']));
  }

  Future<List<DirectMessage>> directMessages(String token, int playerId, {int after = 0}) async => (await directThread(token, playerId, after: after)).messages;

  /// Conversación con «escribiendo…».
  Future<DirectThread> directThread(String token, int playerId, {int after = 0}) async {
    final data = await _json('GET', '/amigos/$playerId/mensajes${after > 0 ? '?despues=$after' : ''}', token: token);
    final list = data['mensajes'];
    return DirectThread(
      messages: list is List ? [for (final m in list.whereType<Map>()) DirectMessage.fromJson(m.cast<String, Object?>())] : const [],
      typing: data['escribiendo'] == true,
    );
  }

  Future<DirectMessage> sendDirectMessage(String token, int playerId, String text) async =>
      DirectMessage.fromJson(_map((await _json('POST', '/amigos/$playerId/mensajes', token: token, body: {'texto': text}))['mensaje']));

  /// Envía una foto (con texto opcional) por mensaje directo.
  Future<DirectMessage> sendDirectPhoto(String token, int playerId, Uint8List bytes, {String text = ''}) async => DirectMessage.fromJson(_map(
      (await _upload('/amigos/$playerId/mensajes', token: token, field: 'foto', bytes: bytes, filename: 'foto.jpg', fields: {if (text.trim().isNotEmpty) 'texto': text.trim()}))['mensaje']));

  /// Envía una nota de voz (AAC .m4a) por mensaje directo.
  Future<DirectMessage> sendDirectVoice(String token, int playerId, Uint8List bytes, {required int seconds}) async => DirectMessage.fromJson(_map(
      (await _upload('/amigos/$playerId/mensajes', token: token, field: 'audio', bytes: bytes, filename: 'nota.m4a', fields: {'segundos': '${seconds.clamp(1, 180)}'}))['mensaje']));

  // --- Plataforma v3: en vivo, grupos de chat y reporte de errores ----------------------------------------------

  /// Clasificación, partidas y transmisión del torneo en curso (no exige sesión).
  Future<LiveBoard> liveBoard() async => LiveBoard.fromJson(await _json('GET', '/en-vivo'));

  Future<ChatGroup> createGroup(String token, String name, List<int> members) async =>
      ChatGroup.fromJson(_map((await _json('POST', '/grupos', token: token, body: {'nombre': name, 'miembros': members}))['grupo']));

  Future<ChatGroup> group(String token, int groupId) async => ChatGroup.fromJson(_map((await _json('GET', '/grupos/$groupId', token: token))['grupo']));

  Future<ChatGroup> renameGroup(String token, int groupId, String name) async =>
      ChatGroup.fromJson(_map((await _json('PUT', '/grupos/$groupId', token: token, body: {'nombre': name}))['grupo']));

  Future<ChatGroup> addGroupMembers(String token, int groupId, List<int> members) async =>
      ChatGroup.fromJson(_map((await _json('POST', '/grupos/$groupId/integrantes', token: token, body: {'miembros': members}))['grupo']));

  /// Salir del grupo (si [playerId] soy yo) o, si lo creé, sacar a alguien.
  Future<String> removeGroupMember(String token, int groupId, int playerId) async =>
      ((await _json('DELETE', '/grupos/$groupId/integrantes/$playerId', token: token))['message'] ?? 'Listo.').toString();

  Future<List<SquadChatMessage>> groupMessages(String token, int groupId, {int after = 0}) async {
    final list = (await _json('GET', '/grupos/$groupId/mensajes${after > 0 ? '?despues=$after' : ''}', token: token))['mensajes'];
    return list is List ? [for (final m in list.whereType<Map>()) SquadChatMessage.fromJson(m.cast<String, Object?>())] : const [];
  }

  Future<void> sendGroupMessage(String token, int groupId, String text) => _json('POST', '/grupos/$groupId/mensajes', token: token, body: {'texto': text});

  /// Registra el teléfono para recibir notificaciones push.
  Future<void> registerPushToken(String token, String fcmToken, {String platform = 'android'}) =>
      _json('POST', '/yo/push', token: token, body: {'token': fcmToken, 'plataforma': platform});

  Future<void> unregisterPushToken(String token, String fcmToken) => _json('DELETE', '/yo/push', token: token, body: {'token': fcmToken});

  /// Avisa al servidor de un error de la app (sin datos personales). Nunca lanza.
  Future<void> reportError({required String message, String stack = '', String version = '', String platform = '', String context = ''}) async {
    try {
      await _json('POST', '/errores', body: {
        'mensaje': message.length > 2000 ? message.substring(0, 2000) : message,
        if (stack.isNotEmpty) 'pila': stack.length > 20000 ? stack.substring(0, 20000) : stack,
        if (version.isNotEmpty) 'version': version,
        if (platform.isNotEmpty) 'plataforma': platform,
        if (context.isNotEmpty) 'contexto': context.length > 200 ? context.substring(0, 200) : context,
      });
    } catch (_) {}
  }

  Future<void> reportMessage(String token, int messageId) => _json('POST', '/mensajes/$messageId/reportar', token: token);

  Future<ActivitySummary> activity(String token) async => ActivitySummary.fromJson(await _json('GET', '/yo/notificaciones', token: token));

  Future<void> markActivityRead(String token) => _json('POST', '/yo/notificaciones/leer', token: token);

  Future<Map<int, PhotoReactions>> photoReactions(String token, List<int> photoIds) async {
    if (photoIds.isEmpty) return const {};
    final data = await _json('GET', '/galeria/reacciones?fotos=${photoIds.join(',')}', token: token);
    final fotos = data['fotos'];
    if (fotos is! Map) return const {};
    return {
      for (final e in fotos.entries)
        if (int.tryParse(e.key.toString()) != null && e.value is Map) int.parse(e.key.toString()): PhotoReactions.fromJson((e.value as Map).cast<String, Object?>()),
    };
  }

  /// Reacciona a una foto (o quita la reacción con `type` null).
  Future<PhotoReactions> reactToPhoto(String token, int photoId, String? type) async =>
      PhotoReactions.fromJson(await _json('POST', '/galeria/$photoId/reaccion', token: token, body: {'tipo': type}));

  // --- Chat de soporte con la organización ------------------------------------

  /// Conversación con la organización (responde desde «Mensajes de la app» del panel).
  Future<List<ChatMessage>> supportMessages(String token) async {
    final list = (await _json('GET', '/yo/mensajes', token: token))['mensajes'];
    return list is List ? list.map(ChatMessage.fromServer).whereType<ChatMessage>().toList() : const [];
  }

  Future<void> sendSupportMessage(String token, String text) => _json('POST', '/yo/mensajes', token: token, body: {'texto': text});

  // --- Escuadras de la app --------------------------------------------------

  Future<SquadOverview> squads(String token) async => SquadOverview.fromJson(await _json('GET', '/escuadras', token: token));

  /// Busca en toda la base: jugadores de la app y jugadores de ediciones anteriores que aún no tienen la app.
  /// [friends]: para agregar amigos (también por nombre y sin exigir el ID de Free Fire vinculado).
  Future<PlayerSearchResult> searchPlayers(String token, String query, {bool friends = false}) async =>
      PlayerSearchResult.fromJson(await _json('GET', '/jugadores/buscar?q=${Uri.encodeQueryComponent(query)}${friends ? '&amigos=1' : ''}', token: token));

  /// Invita de una vez: cuentas de la app, jugadores sin app de la base (refs) e IDs de Free Fire escritos a mano.
  Future<InviteResult> inviteMany(String token, int squadId, {List<int> players = const [], List<int> refs = const [], List<Map<String, String>> gameIds = const []}) async =>
      InviteResult.fromJson(await _json('POST', '/escuadras/$squadId/invitar', token: token, body: {
        if (players.isNotEmpty) 'jugadores': players,
        if (refs.isNotEmpty) 'refs': refs,
        if (gameIds.isNotEmpty) 'ids_juego': gameIds,
      }));

  Future<List<PreviousSquad>> previousSquads(String token) async {
    final list = (await _json('GET', '/escuadras/anteriores', token: token))['escuadras'];
    return list is List ? list.whereType<Map>().map((m) => PreviousSquad.fromJson(m.cast<String, Object?>())).toList() : const [];
  }

  /// Vuelve a armar una escuadra anterior: misma escuadra e invitaciones a todos sus integrantes.
  Future<InviteResult> rebuildSquad(String token, int registrationId) async =>
      InviteResult.fromJson(await _json('POST', '/escuadras/desde-anterior', token: token, body: {'inscripcion_id': registrationId}));

  Future<void> removePendingInvite(String token, int squadId, int pendingId) =>
      _json('DELETE', '/escuadras/$squadId/pendientes/$pendingId', token: token);

  Future<SquadInfo> createSquad(String token, String name) async =>
      SquadInfo.fromJson(_map((await _json('POST', '/escuadras', token: token, body: {'nombre': name}))['escuadra']));

  Future<SquadInfo> invitePlayer(String token, int squadId, int playerId) async =>
      SquadInfo.fromJson(_map((await _json('POST', '/escuadras/$squadId/invitar', token: token, body: {'jugador_id': playerId}))['escuadra']));

  Future<void> respondInvitation(String token, int squadId, {required bool accept}) =>
      _json('POST', '/escuadras/$squadId/responder', token: token, body: {'aceptar': accept});

  /// Escuadra inscrita: el capitán invita a [incomingId] para que entre en lugar de [outgoingId].
  Future<SquadInfo> replaceSquadMember(String token, int squadId, {required int outgoingId, required int incomingId}) async =>
      SquadInfo.fromJson(_map((await _json('POST', '/escuadras/$squadId/reemplazos', token: token, body: {'sale_id': outgoingId, 'entra_id': incomingId}))['escuadra']));

  Future<void> cancelSquadReplacement(String token, int squadId) => _json('DELETE', '/escuadras/$squadId/reemplazos', token: token);

  /// El capitán quita a un jugador o el jugador sale (si sale el capitán, la escuadra se disuelve).
  Future<void> removeFromSquad(String token, int squadId, int playerId) =>
      _json('DELETE', '/escuadras/$squadId/integrantes/$playerId', token: token);

  Future<RegistrationWindowInfo> registrationWindow() async => RegistrationWindowInfo.fromJson(await _json('GET', '/inscripciones/ventana'));

  /// Verifica el cantón con el GPS (mismas reglas del portal) y devuelve el `location_token`.
  Future<String> verifyLocation(
    String token, {
    required int cantonId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? altitude,
    double? speed,
  }) async {
    final data = await _json('POST', '/inscripciones/ubicacion', token: token, body: {
      'location_id': cantonId,
      'latitude': latitude,
      'longitude': longitude,
      if (accuracy != null) 'accuracy': accuracy,
      if (altitude != null) 'altitude': altitude,
      if (speed != null && speed >= 0) 'speed': speed,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    final locationToken = (data['location_token'] ?? '').toString();
    if (locationToken.isEmpty) throw const RunaApiException('No pudimos verificar tu ubicación.');
    return locationToken;
  }

  Future<SquadInfo> registerSquad(
    String token,
    int squadId, {
    required int cantonId,
    String? locationToken,
    required String phone,
  }) async =>
      SquadInfo.fromJson(_map((await _json('POST', '/escuadras/$squadId/inscribir', token: token, body: {
        'location_id': cantonId,
        if (locationToken != null && locationToken.isNotEmpty) 'location_token': locationToken,
        'telefono': phone,
        'acepta_terminos': true,
      }))['escuadra']));

  /// Inscribe una escuadra con los datos que el capitán llena de todos sus integrantes
  /// (mismo flujo y validación que la web). Cada integrante se empadrona después con el
  /// código de seguimiento de la inscripción. Cada `member`: role, first_names, last_names,
  /// cedula, birth_date (YYYY-MM-DD), free_fire_uid, nickname.
  Future<Registration> submitCaptainRegistration(
    String token, {
    required String teamName,
    required int cantonId,
    String? locationToken,
    required String phone,
    required List<Map<String, String>> members,
  }) async {
    final data = await _json('POST', '/yo/inscripciones', token: token, body: {
      'team_name': teamName,
      'location_id': cantonId,
      if (locationToken != null && locationToken.isNotEmpty) 'location_token': locationToken,
      'contact_phone': phone,
      'consent': true,
      'telegram_notice': true,
      'members': members,
    });
    return registrationFrom(_map(data['inscripcion']));
  }

  // --- Fotos y comprobantes -----------------------------------------------------

  /// Sube la foto del jugador (obligatoria para inscribirse). Devuelve el perfil actualizado.
  Future<Map<String, Object?>> uploadPlayerPhoto(String token, Uint8List bytes, {String filename = 'foto.jpg'}) async =>
      _map((await _upload('/yo/foto', token: token, field: 'foto', bytes: bytes, filename: filename))['jugador']);

  /// Foto del propio jugador (null si aún no tiene).
  Future<Uint8List?> playerPhoto(String token) async {
    try {
      final response = await _client.get(uri('/yo/foto'), headers: headers(token: token)).timeout(const Duration(seconds: 20));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) return response.bodyBytes;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Comprobante de pago de una inscripción vinculada a la cuenta.
  Future<Registration> uploadPaymentVoucher(String token, String code, Uint8List bytes, {String filename = 'comprobante.jpg', String? reference}) async {
    final data = await _upload('/yo/inscripciones/$code/pago',
        token: token, field: 'comprobante', bytes: bytes, filename: filename, fields: {if ((reference ?? '').trim().isNotEmpty) 'referencia': reference!.trim()});
    return registrationFrom(_map(data['inscripcion']));
  }

  Future<Map<String, Object?>> _upload(
    String path, {
    required String token,
    required String field,
    required Uint8List bytes,
    required String filename,
    Map<String, String> fields = const {},
  }) {
    final request = http.MultipartRequest('POST', uri(path))
      ..headers.addAll(headers(token: token))
      ..fields.addAll(fields)
      ..files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename));
    return _send(request, timeout: const Duration(seconds: 90));
  }

  Future<Map<String, Object?>> _json(String method, String path, {String? token, Map<String, Object?>? body}) async {
    final request = http.Request(method, uri(path))
      ..headers.addAll(headers(token: token, extra: body == null ? const {} : {'Content-Type': 'application/json'}));
    if (body != null) request.body = jsonEncode(body);
    return _send(request);
  }

  Future<Map<String, Object?>> _send(http.BaseRequest request, {Duration timeout = const Duration(seconds: 12)}) async {
    http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request).timeout(timeout));
    } on TimeoutException {
      throw const RunaApiException('El servidor tardó demasiado. Revisa tu conexión.');
    } catch (_) {
      throw const RunaApiException('Sin conexión con el servidor de Runa Fire.');
    }

    Map<String, Object?> data = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
      if (decoded is Map) data = decoded.cast<String, Object?>();
    } catch (_) {}

    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    var message = (data['message'] ?? '').toString();
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) message = first.first.toString();
    }
    if (response.statusCode == 429) message = 'Demasiados intentos. Espera un momento.';
    if (response.statusCode == 413) message = 'El archivo es muy pesado. Elige una imagen más liviana.';
    throw RunaApiException(
      message.isEmpty ? 'Algo salió mal (${response.statusCode}). Inténtalo de nuevo.' : message,
      code: data['code']?.toString(),
      status: response.statusCode,
    );
  }

  void dispose() => _client.close();

  static Map<String, Object?> _map(Object? raw) => raw is Map ? raw.cast<String, Object?>() : const {};

  /// Inscripciones de la API → modelo de la app. Solo apodos y UID enmascarado (igual que el portal).
  static List<Registration> registrationsFrom(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((item) => registrationFrom(item.cast<String, Object?>())).toList(growable: false);
  }

  static Registration registrationFrom(Map<String, Object?> raw) {
    String text(Object? value) => value == null ? '' : value.toString();
    final status = text(raw['estado']);
    final official = _map(raw['escuadra_oficial']);
    final next = _map(raw['proxima_partida']);
    final payment = PaymentInfo.tryParse(raw['pago']);
    final stage = switch (status) {
      'approved' => next.isNotEmpty ? RegistrationStage.credentials : RegistrationStage.accepted,
      // Edición de pago: hasta verificar el pago la inscripción queda en la etapa «Pago».
      'pending' => payment != null && !payment.verified ? RegistrationStage.payment : RegistrationStage.validating,
      _ => RegistrationStage.submitted,
    };
    final schedule = next.isEmpty
        ? const <ScheduleEntry>[]
        : [
            ScheduleEntry(
              date: DateTime.tryParse(text(next['date'])),
              rawDate: text(next['date']),
              time: text(next['start']),
              activity: [text(next['phase']), if (text(next['slot']).isNotEmpty) 'Slot ${text(next['slot'])}'].where((s) => s.isNotEmpty).join(' · '),
              room: text(next['room']),
            ),
          ];
    final sent = DateTime.tryParse(text(raw['enviada']))?.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');

    return Registration(
      code: text(raw['codigo']),
      team: text(raw['escuadra']),
      eventName: text(raw['evento']),
      canton: text(raw['canton']),
      stage: stage,
      members: [
        for (final member in (raw['integrantes'] is List ? raw['integrantes'] as List : const []).whereType<Map>())
          Member(
            name: text(member['apodo']),
            uid: text(member['uid']),
            role: text(member['rol_texto']).isEmpty ? text(member['rol']) : text(member['rol_texto']),
            verified: member['datos_completos'] == true,
            hasPhoto: member['foto'] == true,
          ),
      ],
      payment: payment,
      history: [
        if (sent != null)
          StageLog(
            stage: RegistrationStage.submitted,
            rawDate: '${two(sent.day)}/${two(sent.month)} · ${two(sent.hour)}:${two(sent.minute)}',
            note: 'Inscripción recibida por la organización.',
          ),
        if (payment != null && payment.verified) const StageLog(stage: RegistrationStage.payment, rawDate: '', note: 'Pago verificado por la organización.'),
        if (status == 'approved') const StageLog(stage: RegistrationStage.accepted, rawDate: '', note: 'Aprobada por la organización.'),
      ],
      schedule: schedule,
      observation: status == 'rejected'
          ? 'Tu inscripción no fue aprobada. Escribe al bot de Telegram con tu código para conocer el motivo.'
          : (official['descalificada'] == true ? 'La escuadra fue descalificada. Escribe al bot de Telegram para más información.' : ''),
    );
  }
}
