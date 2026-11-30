import 'social_models.dart';
import 'v3_models.dart';

export 'v3_models.dart';

/// Modelos de la plataforma: «Mi sala», historial, RUNA XP, ranking, comunidad (muro, historias, comentarios) y
/// chat de escuadra. Todo llega del servidor (`/api/app/v1`).

String _s(Object? v) => v == null ? '' : v.toString().trim();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
String? _url(Object? v) => v is String && v.isNotEmpty ? v : null;
List<Map<String, Object?>> _maps(Object? v) => v is List ? [for (final m in v.whereType<Map>()) m.cast<String, Object?>()] : const [];
FriendCard _card(Object? v) => FriendCard.fromJson(v is Map ? v.cast<String, Object?>() : const {});

/// Sala de una de mis escuadras. Las claves solo llegan si el servidor las autoriza.
class RoomInfo {
  const RoomInfo({required this.squad, required this.state, required this.message, this.tournament = '', this.room = '', this.match = '', this.time, this.roomId, this.password, this.link});

  final String squad;
  final String tournament;

  /// lista · pendiente · sin_sala · oculta · bloqueada
  final String state;
  final String message;
  final String room;
  final String match;
  final DateTime? time;
  final String? roomId;
  final String? password;
  final String? link;

  bool get ready => state == 'lista';

  factory RoomInfo.fromJson(Map<String, Object?> raw) {
    final keys = raw['claves'] is Map ? (raw['claves'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return RoomInfo(
      squad: _s(raw['escuadra']),
      tournament: _s(raw['torneo']),
      state: _s(raw['estado']),
      message: _s(raw['mensaje']),
      room: _s(raw['sala']),
      match: _s(raw['partida']),
      time: DateTime.tryParse(_s(raw['hora']))?.toLocal(),
      roomId: _url(keys['id_sala']),
      password: _url(keys['contrasena']),
      link: _url(keys['link']),
    );
  }

  static List<RoomInfo> listFrom(Object? v) => [for (final m in _maps(v)) RoomInfo.fromJson(m)];
}

class MatchRecord {
  const MatchRecord({required this.tournament, required this.match, required this.squad, required this.kills, this.date = '', this.assists = 0});

  final String tournament;
  final String match;
  final String squad;
  final String date;
  final int kills;
  final int assists;

  factory MatchRecord.fromJson(Map<String, Object?> raw) => MatchRecord(
        tournament: _s(raw['torneo']),
        match: _s(raw['partida']),
        squad: _s(raw['escuadra']),
        date: _s(raw['fecha']),
        kills: _i(raw['bajas']),
        assists: _i(raw['asistencias']),
      );
}

class MatchHistory {
  const MatchHistory({this.matches = const [], this.played = 0, this.kills = 0, this.best = 0});

  final List<MatchRecord> matches;
  final int played;
  final int kills;
  final int best;

  factory MatchHistory.fromJson(Map<String, Object?> raw) {
    final summary = raw['resumen'] is Map ? (raw['resumen'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return MatchHistory(
      matches: [for (final m in _maps(raw['partidas'])) MatchRecord.fromJson(m)],
      played: _i(summary['partidas']),
      kills: _i(summary['bajas']),
      best: _i(summary['mejor']),
    );
  }
}

class XpBadge {
  const XpBadge(this.icon, this.name, this.detail);

  final String icon;
  final String name;
  final String detail;
}

/// RUNA XP: nivel, título, progreso al siguiente nivel, de dónde salen los puntos e insignias.
class XpInfo {
  const XpInfo({this.xp = 0, this.level = 1, this.title = 'Novato', this.from = 0, this.next = 100, this.breakdown = const [], this.badges = const [], this.locked = const [], this.season});

  final int xp;
  final int level;
  final String title;
  final int from;
  final int next;
  final List<(String, int)> breakdown;
  final List<XpBadge> badges;

  /// Logros que faltan, ordenados por los más cercanos.
  final List<XpGoal> locked;

  /// Temporada del mes (puntos de este mes).
  final XpSeason? season;

  double get progress => next <= from ? 1 : ((xp - from) / (next - from)).clamp(0, 1).toDouble();

  factory XpInfo.fromJson(Map<String, Object?> raw) => XpInfo(
        xp: _i(raw['xp']),
        level: _i(raw['nivel']).clamp(1, 999),
        title: _s(raw['titulo']),
        from: _i(raw['actual_desde']),
        next: _i(raw['siguiente']),
        breakdown: [
          for (final p in (raw['desglose'] is List ? raw['desglose'] as List : const []))
            if (p is List && p.length == 2) (_s(p[0]), _i(p[1])),
        ],
        badges: [for (final m in _maps(raw['insignias'])) XpBadge(_s(m['icono']), _s(m['nombre']), _s(m['detalle']))],
        locked: XpGoal.listFrom(raw['por_desbloquear']),
        season: XpSeason.from(raw['temporada']),
      );
}

class RankingEntry {
  const RankingEntry({required this.card, required this.position, required this.xp, required this.level, required this.title, this.me = false});

  final FriendCard card;
  final int position;
  final int xp;
  final int level;
  final String title;
  final bool me;

  factory RankingEntry.fromJson(Map<String, Object?> raw) => RankingEntry(
        card: FriendCard.fromJson(raw),
        position: _i(raw['puesto']),
        xp: _i(raw['xp']),
        level: _i(raw['nivel']),
        title: _s(raw['titulo']),
        me: raw['yo'] == true,
      );
}

/// Reacciones de las publicaciones e historias (clave del servidor → emoji).
const kPostReactions = [('fuego', '🔥'), ('risa', '😂'), ('wow', '😮'), ('rey', '👑')];

String reactionEmoji(String? key) => kPostReactions.firstWhere((r) => r.$1 == key, orElse: () => ('', '🔥')).$2;

/// Publicación del inicio tipo TikTok: foto, clip (hasta 60 s) o texto.
class Post {
  const Post({
    required this.id,
    required this.author,
    this.type = 'photo',
    this.text = '',
    this.photo,
    this.thumb,
    this.video,
    this.videoState,
    this.duration,
    this.challengeId,
    this.challengeTitle = '',
    this.myReaction,
    this.reactions = const {},
    this.likes = 0,
    this.comments = 0,
    this.mine = false,
    this.date,
    this.saved = false,
    this.poll,
  });

  final int id;
  final FriendCard author;
  final String type;
  final String text;
  final String? photo;
  final String? thumb;
  final String? video;

  /// processing · ready · failed (solo clips).
  final String? videoState;
  final int? duration;
  final int? challengeId;
  final String challengeTitle;
  final String? myReaction;
  final Map<String, int> reactions;
  final int likes;
  final int comments;
  final bool mine;
  final DateTime? date;

  /// Guardada por mí (colección privada).
  final bool saved;

  /// Encuesta de la publicación (null si no tiene).
  final PostPoll? poll;

  /// #etiquetas del texto (en minúsculas, sin repetir).
  List<String> get hashtags => {for (final m in RegExp(r'#([\p{L}\p{N}_]{2,30})', unicode: true).allMatches(text)) m.group(1)!.toLowerCase()}.toList();

  bool get liked => myReaction != null;
  bool get isVideo => type == 'video';
  bool get processing => videoState == 'processing';

  Post copyWith({String? text, String? myReaction, bool clearReaction = false, int? likes, int? comments, Map<String, int>? reactions, bool? saved, PostPoll? poll}) => Post(
        id: id,
        author: author,
        type: type,
        text: text ?? this.text,
        photo: photo,
        thumb: thumb,
        video: video,
        videoState: videoState,
        duration: duration,
        challengeId: challengeId,
        challengeTitle: challengeTitle,
        myReaction: clearReaction ? null : (myReaction ?? this.myReaction),
        reactions: reactions ?? this.reactions,
        likes: likes ?? this.likes,
        comments: comments ?? this.comments,
        mine: mine,
        date: date,
        saved: saved ?? this.saved,
        poll: poll ?? this.poll,
      );

  factory Post.fromJson(Map<String, Object?> raw) {
    final challenge = raw['reto'] is Map ? (raw['reto'] as Map).cast<String, Object?>() : null;
    final reactions = raw['reacciones'] is Map ? (raw['reacciones'] as Map).map((k, v) => MapEntry(k.toString(), _i(v))) : <String, int>{};
    return Post(
      id: _i(raw['id']),
      author: _card(raw['jugador']),
      type: _s(raw['tipo']).isEmpty ? 'photo' : _s(raw['tipo']),
      text: _s(raw['texto']),
      photo: _url(raw['foto']),
      thumb: _url(raw['miniatura']) ?? _url(raw['foto']),
      video: _url(raw['video']),
      videoState: _url(raw['video_estado']),
      duration: raw['duracion'] == null ? null : _i(raw['duracion']),
      challengeId: challenge == null ? null : _i(challenge['id']),
      challengeTitle: challenge == null ? '' : _s(challenge['titulo']),
      myReaction: _url(raw['mi_reaccion']) ?? (raw['me_gusta'] == true ? 'fuego' : null),
      reactions: reactions,
      likes: _i(raw['total_me_gusta']),
      comments: _i(raw['total_comentarios']),
      mine: raw['mia'] == true,
      date: DateTime.tryParse(_s(raw['fecha']))?.toLocal(),
      saved: raw['guardada'] == true,
      poll: raw['encuesta'] is Map ? PostPoll.fromJson((raw['encuesta'] as Map).cast<String, Object?>()) : null,
    );
  }

  static List<Post> listFrom(Object? v) => [for (final m in _maps(v)) Post.fromJson(m)];
}

/// Encuesta de una publicación: opciones con votos y mi voto (se puede cambiar).
class PostPoll {
  const PostPoll({required this.options, required this.votes, this.myVote});

  final List<String> options;
  final List<int> votes;
  final int? myVote;

  int get total => votes.fold(0, (a, b) => a + b);
  bool get voted => myVote != null;

  /// Porcentaje (0–1) de la opción [i].
  double share(int i) => total == 0 || i >= votes.length ? 0 : votes[i] / total;

  /// Voto optimista: mueve mi voto a [i] antes de que responda el servidor.
  PostPoll withVote(int i) {
    final next = [...votes];
    if (myVote != null && myVote! < next.length) next[myVote!] = (next[myVote!] - 1).clamp(0, 1 << 30);
    if (i < next.length) next[i] += 1;
    return PostPoll(options: options, votes: next, myVote: i);
  }

  factory PostPoll.fromJson(Map<String, Object?> raw) {
    final options = _maps(raw['opciones']);
    return PostPoll(
      options: [for (final o in options) _s(o['texto'])],
      votes: [for (final o in options) _i(o['votos'])],
      myVote: raw['mi_voto'] == null ? null : _i(raw['mi_voto']),
    );
  }
}

class PostComment {
  const PostComment({
    required this.id,
    required this.author,
    required this.text,
    this.mine = false,
    this.date,
    this.replyTo,
    this.liked = false,
    this.likes = 0,
  });

  final int id;
  final FriendCard author;
  final String text;
  final bool mine;
  final DateTime? date;

  /// Comentario al que responde (un solo nivel).
  final int? replyTo;
  final bool liked;
  final int likes;

  PostComment copyWith({String? text, bool? liked, int? likes}) => PostComment(
        id: id,
        author: author,
        text: text ?? this.text,
        mine: mine,
        date: date,
        replyTo: replyTo,
        liked: liked ?? this.liked,
        likes: likes ?? this.likes,
      );

  factory PostComment.fromJson(Map<String, Object?> raw) => PostComment(
        id: _i(raw['id']),
        author: _card(raw['jugador']),
        text: _s(raw['texto']),
        mine: raw['mio'] == true,
        date: DateTime.tryParse(_s(raw['fecha']))?.toLocal(),
        replyTo: raw['responde_a'] == null ? null : _i(raw['responde_a']),
        liked: raw['me_gusta'] == true,
        likes: _i(raw['total_me_gusta']),
      );
}

/// Ordena comentarios en hilos: cada comentario principal seguido de sus respuestas.
List<PostComment> threadComments(List<PostComment> list) {
  final roots = list.where((c) => c.replyTo == null || !list.any((p) => p.id == c.replyTo)).toList();
  final out = <PostComment>[];
  for (final r in roots) {
    out.add(r);
    out.addAll(list.where((c) => c.replyTo == r.id));
  }
  return out;
}

/// Tendencias de la semana: #etiquetas más usadas y publicaciones top.
class Trending {
  const Trending({this.tags = const [], this.posts = const []});

  final List<(String, int)> tags;
  final List<Post> posts;

  factory Trending.fromJson(Map<String, Object?> raw) => Trending(
        tags: [for (final t in _maps(raw['etiquetas'])) (_s(t['etiqueta']), _i(t['total']))],
        posts: Post.listFrom(raw['publicaciones']),
      );
}

/// Canción de la biblioteca (con licencia) para las historias.
class MusicTrack {
  const MusicTrack({required this.id, required this.title, required this.url, this.artist = '', this.duration, this.start = 0});

  final int id;
  final String title;
  final String artist;
  final String url;
  final int? duration;
  final int start;

  String get label => artist.isEmpty ? title : '$title · $artist';

  factory MusicTrack.fromJson(Map<String, Object?> raw) => MusicTrack(
        id: _i(raw['id']),
        title: _s(raw['titulo']),
        artist: _s(raw['artista']),
        url: _s(raw['url']),
        duration: raw['duracion'] == null ? null : _i(raw['duracion']),
        start: _i(raw['inicio']),
      );

  static List<MusicTrack> listFrom(Object? v) => [for (final m in _maps(v)) MusicTrack.fromJson(m)];
}

class StoryItem {
  const StoryItem({required this.id, this.photo, this.text = '', this.music, this.myReaction, this.views, this.reactions, this.date});

  final int id;
  final String? photo;
  final String text;
  final MusicTrack? music;
  final String? myReaction;

  /// Solo en mis historias.
  final int? views;
  final int? reactions;
  final DateTime? date;

  factory StoryItem.fromJson(Map<String, Object?> raw) => StoryItem(
        id: _i(raw['id']),
        photo: _url(raw['foto']),
        text: _s(raw['texto']),
        music: raw['musica'] is Map ? MusicTrack.fromJson((raw['musica'] as Map).cast<String, Object?>()) : null,
        myReaction: _url(raw['mi_reaccion']),
        views: raw['vistas'] == null ? null : _i(raw['vistas']),
        reactions: raw['reacciones'] == null ? null : _i(raw['reacciones']),
        date: DateTime.tryParse(_s(raw['fecha']))?.toLocal(),
      );
}

/// Historias (24 h) de un jugador.
class StoryGroup {
  const StoryGroup({required this.author, required this.items, this.mine = false, this.allSeen = false});

  final FriendCard author;
  final List<StoryItem> items;
  final bool mine;
  final bool allSeen;

  factory StoryGroup.fromJson(Map<String, Object?> raw) => StoryGroup(
        author: _card(raw['jugador']),
        mine: raw['es_mia'] == true,
        allSeen: raw['todo_visto'] == true,
        items: [for (final m in _maps(raw['items'])) StoryItem.fromJson(m)],
      );
}

/// Quién reaccionó (o vio) algo.
class ReactionEntry {
  const ReactionEntry({required this.card, this.type});

  final FriendCard card;
  final String? type;

  static List<ReactionEntry> listFrom(Object? v) => [
        for (final m in _maps(v)) ReactionEntry(card: _card(m['jugador']), type: _url(m['tipo']) ?? _url(m['reaccion'])),
      ];
}

/// Reto de la comunidad con premio en diamantes.
class Challenge {
  const Challenge({
    required this.id,
    required this.title,
    this.description = '',
    this.kind = '',
    this.ends,
    this.diamonds = 0,
    this.active = false,
    this.joined = false,
    this.participants = 0,
    this.winner,
    this.pendingWinner = false,
  });

  final int id;
  final String title;
  final String description;
  final String kind;
  final DateTime? ends;
  final int diamonds;
  final bool active;
  final bool joined;
  final int participants;
  final FriendCard? winner;
  final bool pendingWinner;

  factory Challenge.fromJson(Map<String, Object?> raw) => Challenge(
        id: _i(raw['id']),
        title: _s(raw['titulo']),
        description: _s(raw['descripcion']),
        kind: _s(raw['tipo']),
        ends: DateTime.tryParse(_s(raw['fin']))?.toLocal(),
        diamonds: _i(raw['diamantes']),
        active: raw['activo'] == true,
        joined: raw['participo'] == true,
        participants: _i(raw['participantes']),
        winner: raw['ganador'] is Map ? _card(raw['ganador']) : null,
        pendingWinner: raw['por_confirmar'] == true,
      );

  static List<Challenge> listFrom(Object? v) => [for (final m in _maps(v)) Challenge.fromJson(m)];
}

class ChallengeEntry {
  const ChallengeEntry({required this.position, required this.votes, required this.post});

  final int position;
  final int votes;
  final Post post;

  static List<ChallengeEntry> listFrom(Object? v) => [
        for (final m in _maps(v)) ChallengeEntry(position: _i(m['puesto']), votes: _i(m['votos']), post: Post.fromJson(m)),
      ];
}

/// Conversación de la bandeja de Chats (amigo o escuadra).
class ChatThread {
  const ChatThread({required this.kind, required this.id, required this.title, this.photo, this.card, this.last = '', this.date, this.unread = 0, this.pending = false});

  /// amigo · escuadra
  final String kind;
  final int id;
  final String title;
  final String? photo;
  final FriendCard? card;
  final String last;
  final DateTime? date;
  final int unread;

  /// Le escribí pero aún no acepta mi solicitud de mensaje.
  final bool pending;

  factory ChatThread.fromJson(Map<String, Object?> raw) => ChatThread(
        kind: _s(raw['tipo']),
        id: _i(raw['id']),
        title: _s(raw['titulo']),
        photo: _url(raw['foto']),
        card: raw['jugador'] is Map ? _card(raw['jugador']) : null,
        last: _s(raw['ultimo']),
        date: DateTime.tryParse(_s(raw['fecha']))?.toLocal(),
        unread: _i(raw['no_leidos']),
        pending: raw['pendiente'] == true,
      );
}

class MessageRequestItem {
  const MessageRequestItem({required this.id, required this.card, this.message = '', this.date});

  final int id;
  final FriendCard card;
  final String message;
  final DateTime? date;

  factory MessageRequestItem.fromJson(Map<String, Object?> raw) => MessageRequestItem(
        id: _i(raw['id']),
        card: _card(raw['jugador']),
        message: _s(raw['mensaje']),
        date: DateTime.tryParse(_s(raw['fecha']))?.toLocal(),
      );
}

class ChatInbox {
  const ChatInbox({this.threads = const [], this.requests = const []});

  final List<ChatThread> threads;
  final List<MessageRequestItem> requests;

  factory ChatInbox.fromJson(Map<String, Object?> raw) => ChatInbox(
        threads: [for (final m in _maps(raw['chats'])) ChatThread.fromJson(m)],
        requests: [for (final m in _maps(raw['solicitudes'])) MessageRequestItem.fromJson(m)],
      );
}

class SquadChatMessage {
  const SquadChatMessage({required this.id, required this.text, required this.nickname, this.photo, this.mine = false, this.date});

  final int id;
  final String text;
  final String nickname;
  final String? photo;
  final bool mine;
  final DateTime? date;

  factory SquadChatMessage.fromJson(Map<String, Object?> raw) {
    final who = raw['jugador'] is Map ? (raw['jugador'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return SquadChatMessage(
      id: _i(raw['id']),
      text: _s(raw['texto']),
      nickname: _s(who['apodo']),
      photo: _url(who['foto']),
      mine: raw['mio'] == true,
      date: DateTime.tryParse(_s(raw['fecha']))?.toLocal(),
    );
  }
}

/// Publicidad / sponsor del inicio (se configura en el panel).
class Promo {
  const Promo({required this.id, required this.title, this.label = 'Sponsor', this.text = '', this.image, this.link, this.button = ''});

  final int id;
  final String title;
  final String label;
  final String text;
  final String? image;
  final String? link;
  final String button;

  factory Promo.fromJson(Map<String, Object?> raw) => Promo(
        id: _i(raw['id']),
        title: _s(raw['titulo']),
        label: _s(raw['etiqueta']).isEmpty ? 'Sponsor' : _s(raw['etiqueta']),
        text: _s(raw['texto']),
        image: _url(raw['imagen']),
        link: _url(raw['enlace']),
        button: _s(raw['boton']),
      );

  static List<Promo> listFrom(Object? v) => [for (final m in _maps(v)) Promo.fromJson(m)];
}
