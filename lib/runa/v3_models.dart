import 'social_models.dart';

// Modelos de la plataforma v3: «En vivo», grupos de chat y logros por desbloquear con la temporada del mes.

String _s(Object? v) => v == null ? '' : v.toString().trim();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse(_s(v)) ?? 0;
String? _url(Object? v) => v is String && v.isNotEmpty ? v : null;
List<Map<String, Object?>> _maps(Object? v) => v is List ? [for (final m in v.whereType<Map>()) m.cast<String, Object?>()] : const [];
DateTime? _date(Object? v) => DateTime.tryParse(_s(v))?.toLocal();

// --- En vivo ---------------------------------------------------------------------------------------------------------

class LiveMatch {
  const LiveMatch({required this.id, required this.name, this.room = '', this.status = '', this.at});

  final int id;
  final String name;
  final String room;

  /// live · upcoming · rescheduled
  final String status;
  final DateTime? at;

  bool get live => status == 'live';
}

class LiveStanding {
  const LiveStanding({required this.position, required this.team, this.canton = '', this.points = 0, this.kills = 0, this.booyahs = 0, this.matches = 0, this.status = ''});

  final int position;
  final String team;
  final String canton;
  final int points;
  final int kills;
  final int booyahs;
  final int matches;

  /// competing · qualified · eliminated …
  final String status;
}

class LivePlayer {
  const LivePlayer({required this.nickname, this.team = '', this.kills = 0, this.matches = 0, this.average = 0});

  final String nickname;
  final String team;
  final int kills;
  final int matches;
  final double average;
}

class LiveStream {
  const LiveStream({required this.title, this.platform = '', this.url, this.status = '', this.at});

  final String title;
  final String platform;
  final String? url;

  /// live · scheduled · finished
  final String status;
  final DateTime? at;

  bool get live => status == 'live';
}

/// Tablero «En vivo»: la misma clasificación, partidas y transmisión que la web.
class LiveBoard {
  const LiveBoard({this.tournament = '', this.phase = '', this.played = 0, this.live = false, this.matches = const [], this.table = const [], this.players = const [], this.stream, this.updated});

  final String tournament;
  final String phase;
  final int played;
  final bool live;
  final List<LiveMatch> matches;
  final List<LiveStanding> table;
  final List<LivePlayer> players;
  final LiveStream? stream;
  final DateTime? updated;

  bool get empty => tournament.isEmpty;

  factory LiveBoard.fromJson(Map<String, Object?> raw) {
    final stream = raw['transmision'] is Map ? (raw['transmision'] as Map).cast<String, Object?>() : null;
    return LiveBoard(
      tournament: _s(raw['torneo']),
      phase: _s(raw['fase']),
      played: _i(raw['partidas_jugadas']),
      live: raw['en_vivo'] == true,
      matches: [
        for (final m in _maps(raw['partidas'])) LiveMatch(id: _i(m['id']), name: _s(m['nombre']), room: _s(m['sala']), status: _s(m['estado']), at: _date(m['hora'])),
      ],
      table: [
        for (final r in _maps(raw['tabla']))
          LiveStanding(
            position: _i(r['posicion']),
            team: _s(r['escuadra']),
            canton: _s(r['canton']),
            points: _i(r['puntos']),
            kills: _i(r['bajas']),
            booyahs: _i(r['booyahs']),
            matches: _i(r['partidas']),
            status: _s(r['estado']),
          ),
      ],
      players: [
        for (final p in _maps(raw['jugadores'])) LivePlayer(nickname: _s(p['apodo']), team: _s(p['escuadra']), kills: _i(p['bajas']), matches: _i(p['partidas']), average: _d(p['promedio'])),
      ],
      stream: stream == null
          ? null
          : LiveStream(title: _s(stream['titulo']), platform: _s(stream['plataforma']), url: _url(stream['url']), status: _s(stream['estado']), at: _date(stream['hora'])),
      updated: _date(raw['actualizado']),
    );
  }
}

// --- Grupos de chat --------------------------------------------------------------------------------------------------

class ChatGroup {
  const ChatGroup({required this.id, required this.name, this.mine = false, this.ownerId = 0, this.meId = 0, this.members = const []});

  final int id;
  final String name;

  /// Lo creé yo (puedo sacar integrantes).
  final bool mine;
  final int ownerId;

  /// Mi id de jugador (para «tú» y «Salir»).
  final int meId;
  final List<FriendCard> members;

  factory ChatGroup.fromJson(Map<String, Object?> raw) => ChatGroup(
        id: _i(raw['id']),
        name: _s(raw['nombre']),
        mine: raw['mio'] == true,
        ownerId: _i(raw['creador_id']),
        meId: _i(raw['yo_id']),
        members: [for (final m in _maps(raw['miembros'])) FriendCard.fromJson(m)],
      );
}

// --- Logros y temporada ----------------------------------------------------------------------------------------------

/// Logro aún bloqueado, con cuánto le falta.
class XpGoal {
  const XpGoal({required this.icon, required this.name, required this.detail, this.current = 0, this.goal = 1});

  final String icon;
  final String name;
  final String detail;
  final int current;
  final int goal;

  double get progress => goal <= 0 ? 1 : (current / goal).clamp(0, 1).toDouble();

  static List<XpGoal> listFrom(Object? raw) => [
        for (final m in _maps(raw)) XpGoal(icon: _s(m['icono']), name: _s(m['nombre']), detail: _s(m['detalle']), current: _i(m['actual']), goal: _i(m['meta'])),
      ];
}

/// Temporada = el mes en curso (se reinicia el día 1).
class XpSeason {
  const XpSeason({required this.name, this.ends, this.points = 0, this.breakdown = const []});

  final String name;
  final DateTime? ends;
  final int points;
  final List<(String, int)> breakdown;

  int get daysLeft => ends == null ? 0 : ends!.difference(DateTime.now()).inDays.clamp(0, 31);

  static XpSeason? from(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, Object?>();
    return XpSeason(
      name: _s(m['nombre']),
      ends: _date(m['termina']),
      points: _i(m['puntos']),
      breakdown: [
        for (final p in (m['desglose'] is List ? m['desglose'] as List : const []))
          if (p is List && p.length == 2) (_s(p[0]), _i(p[1])),
      ],
    );
  }
}
