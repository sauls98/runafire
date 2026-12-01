/// Mini red social de la app (API privada): amigos, perfiles, mensajes, notificaciones y reacciones.
library;

/// Modo citas desactivado en la app (App Store: edad 16+, igual que el torneo). Para volver a mostrarlo: true.
const kDatingFeature = false;

String _s(Object? v) => v == null ? '' : v.toString().replaceAll(RegExp('[\u3164\u115F\u1160\uFFA0\u2800]'), ' ').trim();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
List<Map<String, Object?>> _maps(Object? v) =>
    v is List ? [for (final m in v.whereType<Map>()) m.cast<String, Object?>()] : const [];

/// Jugador de la app tal como lo ven los demás: apodo, foto de Google, cantón, UID enmascarado y su escuadra.
class FriendCard {
  const FriendCard({
    required this.id,
    required this.nickname,
    this.photo,
    this.canton = '',
    this.uid = '',
    this.squad = '',
    this.requestId = 0,
    this.unread = 0,
    this.verified = false,
    this.accountVerified = false,
  });

  /// Ya jugó un torneo Runa Fire con este ID (insignia ✅).
  final bool verified;

  /// La organización verificó sus redes (insignia dorada de cuenta verificada).
  final bool accountVerified;

  final int id;
  final String nickname;
  final String? photo;
  final String canton;
  final String uid;
  final String squad;
  final int requestId;
  final int unread;

  factory FriendCard.fromJson(Map<String, Object?> raw) => FriendCard(
        id: _i(raw['id']),
        nickname: _s(raw['apodo']),
        photo: raw['foto'] is String && (raw['foto'] as String).isNotEmpty ? raw['foto'] as String : null,
        canton: _s(raw['canton']),
        uid: _s(raw['uid']),
        squad: _s(raw['escuadra']),
        requestId: _i(raw['solicitud_id']),
        unread: _i(raw['no_leidos']),
        verified: raw['verificado'] == true,
        accountVerified: raw['cuenta_verificada'] == true,
      );
}

class FriendsOverview {
  const FriendsOverview({this.friends = const [], this.received = const [], this.sent = const []});

  final List<FriendCard> friends;
  final List<FriendCard> received;
  final List<FriendCard> sent;

  factory FriendsOverview.fromJson(Map<String, Object?> raw) => FriendsOverview(
        friends: _maps(raw['amigos']).map(FriendCard.fromJson).toList(),
        received: _maps(raw['recibidas']).map(FriendCard.fromJson).toList(),
        sent: _maps(raw['enviadas']).map(FriendCard.fromJson).toList(),
      );
}

class ProfileSquad {
  const ProfileSquad({required this.name, this.tournament = '', this.role = '', this.status = ''});

  final String name;
  final String tournament;
  final String role;
  final String status;
}

/// Perfil público con escuadras y estadísticas del juego en Runa Fire.
class PublicPlayerProfile {
  const PublicPlayerProfile({
    required this.card,
    required this.relation,
    this.requestId = 0,
    this.squads = const [],
    this.stats = const {},
    this.friends = 0,
    this.photos = const [],
    this.canReact = false,
    this.profile = const SocialProfile(),
    this.inCommon = const [],
    this.since,
    this.posts = 0,
    this.birthday = '',
    this.lastActive,
    this.level = 1,
    this.title = '',
    this.badges = const [],
    this.challengesWon = 0,
    this.xpRaw = const {},
    this.tiktok = '',
    this.instagram = '',
  });

  /// Redes vinculadas (usuario sin @).
  final String tiktok;
  final String instagram;

  /// RUNA XP: nivel, título, insignias (icono, nombre) y retos ganados.
  final int level;
  final String title;
  final List<(String, String)> badges;
  final int challengesWon;
  final Map<String, Object?> xpRaw;

  /// En Runa Fire desde, publicaciones, cumpleaños (día y mes, si lo muestra) y última conexión.
  final DateTime? since;
  final int posts;
  final String birthday;
  final DateTime? lastActive;

  final FriendCard card;
  final SocialProfile profile;
  final List<String> inCommon;

  /// Fotos personales del perfil; [canReact] = son amigos (amistad aceptada o match).
  final List<ProfilePhoto> photos;
  final bool canReact;

  /// yo · amigo · enviada · recibida · ninguna
  final String relation;
  final int requestId;
  final List<ProfileSquad> squads;
  final Map<String, num> stats;
  final int friends;

  factory PublicPlayerProfile.fromJson(Map<String, Object?> raw) {
    final stats = raw['estadisticas'] is Map ? (raw['estadisticas'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return PublicPlayerProfile(
      card: FriendCard.fromJson(raw),
      relation: _s(raw['relacion']),
      requestId: _i(raw['solicitud_id']),
      friends: _i(raw['amigos']),
      squads: [
        for (final s in _maps(raw['escuadras']))
          ProfileSquad(name: _s(s['nombre']), tournament: _s(s['torneo']), role: _s(s['rol']), status: _s(s['estado'])),
      ],
      stats: {for (final e in stats.entries) if (e.value is num) e.key: e.value as num},
      photos: ProfilePhoto.listFrom(raw['fotos']),
      canReact: raw['puede_reaccionar'] == true,
      profile: SocialProfile.from(raw['perfil']),
      inCommon: _strs(raw['en_comun']),
      since: DateTime.tryParse(_s(raw['desde']))?.toLocal(),
      posts: _i(raw['publicaciones']),
      birthday: _s(raw['cumpleanos']),
      lastActive: DateTime.tryParse(_s(raw['activo']))?.toLocal(),
      level: _i(raw['nivel']) < 1 ? 1 : _i(raw['nivel']),
      title: _s(raw['titulo']),
      badges: [for (final m in _maps(raw['insignias'])) (_s(m['icono']), _s(m['nombre']))],
      challengesWon: _i(raw['retos_ganados']),
      xpRaw: raw['xp'] is Map ? (raw['xp'] as Map).cast<String, Object?>() : const {},
      tiktok: raw['redes'] is Map ? _s((raw['redes'] as Map)['tiktok']) : '',
      instagram: raw['redes'] is Map ? _s((raw['redes'] as Map)['instagram']) : '',
    );
  }
}

class DirectMessage {
  const DirectMessage({required this.id, required this.text, required this.mine, required this.at, this.read = false, this.photo, this.audio, this.audioSeconds = 0});

  final int id;
  final String text;
  final bool mine;
  final DateTime at;
  final bool read;

  /// Foto enviada en el mensaje (URL pública).
  final String? photo;

  /// Nota de voz (URL pública) y su duración en segundos.
  final String? audio;
  final int audioSeconds;

  factory DirectMessage.fromJson(Map<String, Object?> raw) => DirectMessage(
        id: _i(raw['id']),
        text: _s(raw['texto']),
        mine: raw['mio'] == true,
        at: DateTime.tryParse(_s(raw['fecha']))?.toLocal() ?? DateTime.now(),
        read: raw['leido'] == true,
        photo: raw['foto'] is String && (raw['foto'] as String).isNotEmpty ? raw['foto'] as String : null,
        audio: raw['audio'] is String && (raw['audio'] as String).isNotEmpty ? raw['audio'] as String : null,
        audioSeconds: _i(raw['audio_segundos']),
      );
}

/// Conversación directa: mensajes y si el otro está escribiendo.
class DirectThread {
  const DirectThread({required this.messages, this.typing = false});

  final List<DirectMessage> messages;
  final bool typing;
}

class ActivityNotice {
  const ActivityNotice({required this.id, required this.type, required this.title, this.text = '', this.playerId = 0, this.squadId = 0, required this.at, this.read = false});

  final int id;

  /// friend_request · friend_accepted · message · support
  final String type;
  final String title;
  final String text;
  final int playerId;

  /// Escuadra de una invitación (`squad_invite`) o de su respuesta (`squad`).
  final int squadId;
  final DateTime at;
  final bool read;

  factory ActivityNotice.fromJson(Map<String, Object?> raw) {
    final data = raw['datos'] is Map ? (raw['datos'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return ActivityNotice(
      id: _i(raw['id']),
      type: _s(raw['tipo']),
      title: _s(raw['titulo']),
      text: _s(raw['texto']),
      playerId: _i(data['jugador_id']),
      squadId: _i(data['escuadra_id']),
      at: DateTime.tryParse(_s(raw['fecha']))?.toLocal() ?? DateTime.now(),
      read: raw['leida'] == true,
    );
  }
}

class ActivitySummary {
  const ActivitySummary({this.unread = 0, this.unreadMessages = 0, this.requests = 0, this.items = const []});

  final int unread;
  final int unreadMessages;
  final int requests;
  final List<ActivityNotice> items;

  /// Insignia de la pestaña Amigos: solicitudes por responder + mensajes sin leer.
  int get friendsBadge => requests + unreadMessages;

  factory ActivitySummary.fromJson(Map<String, Object?> raw) => ActivitySummary(
        unread: _i(raw['no_leidas']),
        unreadMessages: _i(raw['mensajes_sin_leer']),
        requests: _i(raw['solicitudes']),
        items: _maps(raw['notificaciones']).map(ActivityNotice.fromJson).toList(),
      );
}

/// Reacciones de una foto: total, cuántas de cada tipo y la mía.
class PhotoReactions {
  const PhotoReactions({this.total = 0, this.byType = const {}, this.mine});

  final int total;
  final Map<String, int> byType;
  final String? mine;

  static const types = <String, String>{'like': '👍', 'love': '❤️', 'haha': '😂', 'wow': '😮', 'fire': '🔥', 'sad': '😢'};
  static const labels = <String, String>{'like': 'Me gusta', 'love': 'Me encanta', 'haha': 'Me divierte', 'wow': 'Me asombra', 'fire': 'Está brutal', 'sad': 'Me entristece'};

  factory PhotoReactions.fromJson(Map<String, Object?> raw) {
    final byType = raw['por_tipo'] is Map ? (raw['por_tipo'] as Map).cast<String, Object?>() : const <String, Object?>{};
    final mine = _s(raw['mia']);
    return PhotoReactions(
      total: _i(raw['total']),
      byType: {for (final e in byType.entries) e.key: _i(e.value)},
      mine: mine.isEmpty ? null : mine,
    );
  }

  /// Los 3 tipos más usados (para mostrar junto al total, como en Facebook).
  List<String> get top {
    final entries = byType.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in entries.take(3)) types[e.key] ?? ''];
  }
}

/// Foto personal del perfil social con sus reacciones (solo los amigos pueden reaccionar).
class ProfilePhoto {
  const ProfilePhoto({required this.id, required this.url, required this.thumb, this.reactions = const PhotoReactions()});

  final int id;
  final String url;
  final String thumb;
  final PhotoReactions reactions;

  factory ProfilePhoto.fromJson(Map<String, Object?> raw) => ProfilePhoto(
        id: _i(raw['id']),
        url: _s(raw['url']),
        thumb: _s(raw['miniatura']).isEmpty ? _s(raw['url']) : _s(raw['miniatura']),
        reactions: raw['reacciones'] is Map ? PhotoReactions.fromJson((raw['reacciones'] as Map).cast<String, Object?>()) : const PhotoReactions(),
      );

  static List<ProfilePhoto> listFrom(Object? raw) => _maps(raw).map(ProfilePhoto.fromJson).toList();
}

/// Tarjeta de «Descubrir» (tipo Tinder): jugador, sus fotos y sus estadísticas.
class DiscoverCard {
  const DiscoverCard({
    required this.card,
    this.photos = const [],
    this.stats = const {},
    this.profile = const SocialProfile(),
    this.inCommon = const [],
    this.compatibility = 0,
    this.reasons = const [],
    this.distance,
  });

  /// Compatibilidad 0–100 calculada en el servidor con datos reales (ubicación, rango, roles, horario, gustos…).
  final int compatibility;

  /// Por qué es compatible («📍 A menos de 5 km», «🎯 Sniper complementa tu rol»…).
  final List<String> reasons;

  /// Distancia en rangos («A menos de 5 km»); nunca la ubicación exacta.
  final String? distance;

  final FriendCard card;
  final List<ProfilePhoto> photos;
  final Map<String, num> stats;
  final SocialProfile profile;

  /// Lo que tenemos en común (gustos, qué buscamos, horario, modo).
  final List<String> inCommon;

  factory DiscoverCard.fromJson(Map<String, Object?> raw) {
    final stats = raw['estadisticas'] is Map ? (raw['estadisticas'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return DiscoverCard(
      card: FriendCard.fromJson(raw),
      photos: ProfilePhoto.listFrom(raw['fotos']),
      stats: {for (final e in stats.entries) if (e.value is num) e.key: e.value as num},
      profile: SocialProfile.from(raw['perfil']),
      inCommon: _strs(raw['en_comun']),
      compatibility: _i(raw['compatibilidad']),
      reasons: _strs(raw['motivos']),
      distance: raw['distancia'] == null ? null : _s(raw['distancia']),
    );
  }
}

List<String> _strs(Object? v) => v is List ? [for (final x in v) if (x != null) x.toString()] : const [];

/// «Mi perfil social» (gamer): descripción, qué busca, gustos, rol, modo, rango, horario y personaje favorito.
class SocialProfile {
  const SocialProfile({
    this.datingEnabled,
    this.canDate = false,
    this.showBirthday,
    this.tiktok,
    this.instagram,
    this.accountVerified = false,
    this.bio = '',
    this.lookingFor = const [],
    this.lookingForText = const [],
    this.interests = const [],
    this.role,
    this.mode,
    this.rank,
    this.playTime,
    this.character,
    this.discoverable = true,
    this.status = '',
    this.style,
    this.device,
    this.weapon = '',
    this.color = '#f5a900',
    this.colorKey = 'oro',
    this.lookingNow = false,
  });

  /// Modo citas (null = no se envía al guardar). Solo mayores de 18 ([canDate]).
  final bool? datingEnabled;
  final bool canDate;

  /// Mostrar mi cumpleaños (día y mes) en mi perfil.
  final bool? showBirthday;

  /// TikTok / Instagram (null = no se envían al guardar) y si la organización ya los verificó.
  final String? tiktok;
  final String? instagram;
  final bool accountVerified;

  /// Frase de estado, estilo de juego, dispositivo, arma favorita y color del perfil.
  final String status;
  final String? style;
  final String? device;
  final String weapon;
  final String color;
  final String colorKey;

  /// «Busco escuadra ya» activo.
  final bool lookingNow;

  final String bio;
  final List<String> lookingFor;
  final List<String> lookingForText;
  final List<String> interests;
  final String? role;
  final String? mode;
  final String? rank;
  final String? playTime;
  final String? character;
  final bool discoverable;

  bool get isEmpty =>
      bio.isEmpty && lookingFor.isEmpty && interests.isEmpty && role == null && mode == null && rank == null && playTime == null && (character ?? '').isEmpty;

  /// Rol, rango, modo, horario y personaje en etiquetas.
  List<String> get gamerTags => [
        if (role != null) '🎯 $role',
        if (rank != null) '🏅 $rank',
        if (mode != null) '🎮 $mode',
        if (playTime != null) '🕒 $playTime',
        if (style != null) '⚔️ $style',
        if (device != null) '📱 $device',
        if (weapon.isNotEmpty) '🔫 $weapon',
        if ((character ?? '').isNotEmpty) '🦸 $character',
      ];

  static String? _opt(Object? v) => v == null || v.toString().isEmpty ? null : v.toString();

  factory SocialProfile.fromJson(Map<String, Object?> raw) => SocialProfile(
        bio: _s(raw['bio']),
        lookingFor: _strs(raw['busco']),
        lookingForText: _strs(raw['busco_texto']),
        interests: _strs(raw['gustos']),
        role: _opt(raw['rol']),
        mode: _opt(raw['modo']),
        rank: _opt(raw['rango']),
        playTime: _opt(raw['horario']),
        character: _opt(raw['personaje']),
        discoverable: raw['visible_en_descubrir'] != false,
        status: _s(raw['estado']),
        style: _opt(raw['estilo']),
        device: _opt(raw['dispositivo']),
        weapon: _s(raw['arma']),
        color: _s(raw['color']).isEmpty ? '#f5a900' : _s(raw['color']),
        colorKey: _s(raw['color_clave']).isEmpty ? 'oro' : _s(raw['color_clave']),
        lookingNow: raw['busca_escuadra_ya'] == true,
        datingEnabled: raw.containsKey('modo_citas') ? raw['modo_citas'] == true : null,
        canDate: raw['puede_citas'] == true,
        showBirthday: raw.containsKey('mostrar_cumpleanos') ? raw['mostrar_cumpleanos'] == true : null,
        tiktok: raw.containsKey('tiktok') ? _s(raw['tiktok']) : null,
        instagram: raw.containsKey('instagram') ? _s(raw['instagram']) : null,
        accountVerified: raw['cuenta_verificada'] == true,
      );

  static SocialProfile from(Object? raw) => raw is Map ? SocialProfile.fromJson(raw.cast<String, Object?>()) : const SocialProfile();

  Map<String, Object?> toJson() => {
        'bio': bio,
        'busco': lookingFor,
        'gustos': interests,
        'rol': role,
        'modo': mode,
        'rango': rank,
        'horario': playTime,
        'personaje': character,
        'visible_en_descubrir': discoverable,
        if (datingEnabled != null) 'modo_citas': datingEnabled,
        if (showBirthday != null) 'mostrar_cumpleanos': showBirthday,
        if (tiktok != null) 'tiktok': tiktok,
        if (instagram != null) 'instagram': instagram,
        'estado': status,
        'estilo': style,
        'dispositivo': device,
        'arma': weapon,
        'color': colorKey,
      };
}

/// Opciones del perfil social que envía el servidor.
class SocialOptions {
  const SocialOptions({
    this.lookingFor = const [],
    this.interestGroups = const [],
    this.roles = const [],
    this.modes = const [],
    this.ranks = const [],
    this.playTimes = const [],
    this.styles = const [],
    this.devices = const [],
    this.colors = const [],
  });

  final List<String> styles;
  final List<String> devices;

  /// (clave, color hex) del perfil.
  final List<(String, String)> colors;

  final List<(String, String)> lookingFor;
  final List<(String, List<String>)> interestGroups;
  final List<String> roles;
  final List<String> modes;
  final List<String> ranks;
  final List<String> playTimes;

  factory SocialOptions.fromJson(Map<String, Object?> raw) => SocialOptions(
        lookingFor: [for (final m in _maps(raw['busco'])) (_s(m['clave']), _s(m['texto']))],
        interestGroups: [for (final m in _maps(raw['gustos'])) (_s(m['grupo']), _strs(m['opciones']))],
        roles: _strs(raw['roles']),
        modes: _strs(raw['modos']),
        ranks: _strs(raw['rangos']),
        playTimes: _strs(raw['horarios']),
        styles: _strs(raw['estilos']),
        devices: _strs(raw['dispositivos']),
        colors: [for (final m in _maps(raw['colores'])) (_s(m['clave']), _s(m['hex']))],
      );
}

class MySocialProfile {
  const MySocialProfile({required this.profile, required this.photos, required this.options, this.myId = 0, this.nickname = ''});

  final int myId;
  final String nickname;

  final SocialProfile profile;
  final List<ProfilePhoto> photos;
  final SocialOptions options;

  factory MySocialProfile.fromJson(Map<String, Object?> raw) => MySocialProfile(
        profile: SocialProfile.from(raw['perfil']),
        photos: ProfilePhoto.listFrom(raw['fotos']),
        options: raw['opciones'] is Map ? SocialOptions.fromJson((raw['opciones'] as Map).cast<String, Object?>()) : const SocialOptions(),
        myId: raw['jugador'] is Map ? _i((raw['jugador'] as Map)['id']) : 0,
        nickname: raw['jugador'] is Map ? _s((raw['jugador'] as Map)['apodo']) : '',
      );
}

/// Preferencias de Match (filtros): distancia, cantón, rango, qué buscan, roles, solo con fotos, verificados.
class DiscoverPrefs {
  const DiscoverPrefs({
    this.maxKm,
    this.sameCanton = false,
    this.rankMin,
    this.rankMax,
    this.lookingFor = const [],
    this.roles = const [],
    this.withPhotos = false,
    this.verifiedOnly = false,
  });

  final int? maxKm;
  final bool sameCanton;
  final String? rankMin;
  final String? rankMax;
  final List<String> lookingFor;
  final List<String> roles;
  final bool withPhotos;
  final bool verifiedOnly;

  int get activeCount =>
      (maxKm != null ? 1 : 0) + (sameCanton ? 1 : 0) + (rankMin != null ? 1 : 0) + (rankMax != null ? 1 : 0) + (lookingFor.isNotEmpty ? 1 : 0) + (roles.isNotEmpty ? 1 : 0) + (withPhotos ? 1 : 0) + (verifiedOnly ? 1 : 0);

  factory DiscoverPrefs.fromJson(Map<String, Object?> raw) => DiscoverPrefs(
        maxKm: raw['distancia_km'] is num ? (raw['distancia_km'] as num).toInt() : null,
        sameCanton: raw['solo_mi_canton'] == true,
        rankMin: raw['rango_min'] == null ? null : _s(raw['rango_min']),
        rankMax: raw['rango_max'] == null ? null : _s(raw['rango_max']),
        lookingFor: _strs(raw['busco']),
        roles: _strs(raw['roles']),
        withPhotos: raw['solo_con_fotos'] == true,
        verifiedOnly: raw['solo_verificados'] == true,
      );

  static DiscoverPrefs from(Object? raw) => raw is Map ? DiscoverPrefs.fromJson(raw.cast<String, Object?>()) : const DiscoverPrefs();

  Map<String, Object?> toJson() => {
        'distancia_km': maxKm,
        'solo_mi_canton': sameCanton,
        'rango_min': rankMin,
        'rango_max': rankMax,
        'busco': lookingFor,
        'roles': roles,
        'solo_con_fotos': withPhotos,
        'solo_verificados': verifiedOnly,
      };
}

class BlockedPlayer {
  const BlockedPlayer({required this.id, required this.nickname, this.photo});

  final int id;
  final String nickname;
  final String? photo;
}

/// Motivos para reportar un perfil (los mismos que revisa el panel).
const kReportReasons = <(String, String)>[
  ('spam', 'Spam o publicidad'),
  ('acoso', 'Acoso o insultos'),
  ('fotos', 'Fotos inapropiadas'),
  ('estafa', 'Estafa o venta de cuentas'),
  ('suplantacion', 'Se hace pasar por otra persona'),
  ('menor', 'Contenido inapropiado con menores'),
  ('otro', 'Otro motivo'),
];
