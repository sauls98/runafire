import 'dart:convert';

import 'dates.dart';

/// Caracteres de relleno que los jugadores usan en sus apodos de Free Fire y que muchas fuentes muestran como ▯.
final _fillers = RegExp('[\u3164\u115F\u1160\uFFA0\u2800\u200B\u200C\u200D\u2060\uFEFF]');

/// Texto listo para mostrar: sin rellenos invisibles ni espacios de más.
String cleanDisplayText(String value) => value.replaceAll(_fillers, ' ').replaceAll(RegExp(r'\s{2,}'), ' ').trim();

String _text(Object? value) {
  if (value == null) return '';
  if (value is String) return cleanDisplayText(value);
  if (value is num || value is bool) return value.toString();
  return '';
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

List<Object?> _list(Object? value) => value is List ? value : const [];

List<String> _strings(Object? value) => _list(value)
    .map(_text)
    .where((item) => item.isNotEmpty)
    .toList(growable: false);

String _slug(String value) {
  final normalized = value
      .toLowerCase()
      .replaceAll(RegExp(r'[áàä]'), 'a')
      .replaceAll(RegExp(r'[éèë]'), 'e')
      .replaceAll(RegExp(r'[íìï]'), 'i')
      .replaceAll(RegExp(r'[óòö]'), 'o')
      .replaceAll(RegExp(r'[úùü]'), 'u')
      .replaceAll(RegExp(r'[ñ]'), 'n')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return normalized.isEmpty ? 'item' : normalized;
}

String _uniqueId(String base, Set<String> used) {
  var id = base;
  var counter = 2;
  while (used.contains(id)) {
    id = '$base-$counter';
    counter++;
  }
  used.add(id);
  return id;
}

enum RegistrationWindow {
  none,
  soon,
  open,
  closed;

  static RegistrationWindow parse(Object? raw) {
    switch (_text(raw).toLowerCase()) {
      case 'abiertas':
      case 'abierta':
      case 'open':
        return RegistrationWindow.open;
      case 'cerradas':
      case 'cerrada':
      case 'closed':
        return RegistrationWindow.closed;
      case 'proximamente':
      case 'próximamente':
      case 'soon':
        return RegistrationWindow.soon;
      default:
        return RegistrationWindow.none;
    }
  }
}

class Session {
  const Session({required this.time, required this.activity});

  final String time;
  final String activity;

  String get timeLabel => formatTimeLabel(time);

  static Session? tryParse(Object? raw) {
    if (raw is String) {
      final activity = raw.trim();
      if (activity.isEmpty) return null;
      return Session(time: '', activity: activity);
    }
    if (raw is! Map) return null;

    final time = _text(raw['hora'] ?? raw['time'] ?? raw['hour']);
    final activity = _text(
      raw['actividad'] ??
          raw['activity'] ??
          raw['titulo'] ??
          raw['title'] ??
          raw['nombre'] ??
          raw['name'],
    );
    if (time.isEmpty && activity.isEmpty) return null;
    return Session(time: time, activity: activity);
  }
}

/// Página de la edición en la web (cronograma, partidas, clasificación, ganadores…).
class WebLink {
  const WebLink({required this.title, required this.url});

  final String title;
  final String url;

  static List<WebLink> parseList(Object? raw) => [
        for (final item in _list(raw))
          if (item is Map && _text(item['titulo']).isNotEmpty && _text(item['enlace']).isNotEmpty)
            WebLink(title: _text(item['titulo']), url: _text(item['enlace'])),
      ];
}

class EventItem {
  const EventItem({
    required this.id,
    required this.name,
    required this.place,
    required this.rawDate,
    required this.date,
    this.timeLabel,
    this.hour,
    this.minute,
    this.description = '',
    this.sessions = const [],
    this.cover = '',
    this.modality = '',
    this.game = '',
    this.slots,
    this.registered,
    this.window = RegistrationWindow.none,
    this.closesOn,
    this.registrationOpensAt,
    this.registrationClosesAt,
    this.kickoffAt,
    this.prize = '',
    this.fee = '',
    this.rules = const [],
    this.webLinks = const [],
  });

  /// Páginas de la edición en la web (cronograma, partidas, clasificación…).
  final List<WebLink> webLinks;

  final String id;
  final String name;
  final String place;
  /// Imagen de portada (ruta de asset).
  final String cover;
  /// Modalidad: «Escuadra 4v4», «Duelo 1v1»…
  final String modality;
  final String game;
  /// Cupos totales e inscritos (para la barra de ocupación).
  final int? slots;
  final int? registered;
  final RegistrationWindow window;
  final DateTime? closesOn;

  /// Hora exacta de apertura y cierre de inscripciones y arranque del torneo (para los contadores).
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final DateTime? kickoffAt;

  /// Contador que corresponde ahora: (texto, hora objetivo) o null.
  /// Programadas → «Inscripciones abren en»; abiertas → «Inscripciones cierran en»; si no, «El torneo arranca en».
  (String, DateTime)? get countdown {
    final now = DateTime.now();
    final opens = registrationOpensAt;
    final closes = registrationClosesAt;
    final kickoff = kickoffAt;
    if (window == RegistrationWindow.soon && opens != null && opens.isAfter(now)) return ('Inscripciones abren en', opens);
    if (registrationOpen && closes != null && closes.isAfter(now)) return ('Inscripciones cierran en', closes);
    if (kickoff != null && kickoff.isAfter(now)) return ('El torneo arranca en', kickoff);
    final start = startsAt;
    if (opens == null && closes == null && kickoff == null && start != null && start.isAfter(now)) return ('El evento empieza en', start);
    return null;
  }
  final String prize;
  final String fee;
  final List<String> rules;

  /// Lo decide el servidor (`inscripciones: abiertas`) y la fecha de cierre; la fecha del evento no cuenta
  /// (una edición en curso puede haber empezado y seguir con inscripciones abiertas).
  bool get registrationOpen {
    if (window != RegistrationWindow.open) return false;
    final closes = closesOn;
    if (closes != null) return !closes.isBefore(_today());
    return !isPast;
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  double? get occupancy {
    final total = slots;
    final taken = registered;
    if (total == null || taken == null || total <= 0) return null;
    return (taken / total).clamp(0, 1).toDouble();
  }

  int? get slotsLeft {
    final total = slots;
    final taken = registered;
    if (total == null || taken == null) return null;
    return (total - taken).clamp(0, total);
  }
  final String rawDate;
  final DateTime? date;
  final String? timeLabel;
  final int? hour;
  final int? minute;
  final String description;
  final List<Session> sessions;

  DateTime? get startsAt {
    final day = date;
    if (day == null) return null;
    return DateTime(day.year, day.month, day.day, hour ?? 9, minute ?? 0);
  }

  bool get hasDate => date != null;

  bool get isPast {
    final day = date;
    if (day == null) return false;
    // Con inscripciones abiertas el evento sigue vigente aunque su fecha de inicio ya pasó.
    if (closesOn != null && registrationOpen) return false;
    return day.isBefore(_today());
  }

  bool get isToday {
    final day = date;
    if (day == null) return false;
    final now = DateTime.now();
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }

  String get dateLabel => date != null ? formatLongDate(date!) : rawDate;

  String get timeLabelOrEmpty {
    final label = timeLabel;
    if (label == null || label.isEmpty) return '';
    return formatTimeLabel(label);
  }

  static EventItem? tryParse(Object? raw, Set<String> usedIds) {
    if (raw is String) {
      final name = raw.trim();
      if (name.isEmpty) return null;
      return EventItem(
        id: _uniqueId('evento-${_slug(name)}', usedIds),
        name: name,
        place: '',
        rawDate: '',
        date: null,
      );
    }
    if (raw is! Map) return null;

    final name = _text(raw['nombre'] ?? raw['name'] ?? raw['titulo'] ?? raw['title']);
    if (name.isEmpty) return null;

    final place = _text(
      raw['lugar'] ?? raw['place'] ?? raw['sede'] ?? raw['ubicacion'] ?? raw['venue'],
    );
    final rawDate = _text(raw['fecha'] ?? raw['date'] ?? raw['dia']);
    final date = parseLooseDate(rawDate);

    final rawTime = _text(raw['hora'] ?? raw['time'] ?? raw['horaInicio'] ?? raw['startTime']);
    final parsedTime = parseLooseTime(rawTime);

    final description = _text(
      raw['descripcion'] ?? raw['description'] ?? raw['detalle'] ?? raw['resumen'],
    );

    final programRaw = raw['programa'] ?? raw['program'] ?? raw['agenda'] ?? raw['actividades'];
    final sessions = <Session>[];
    if (programRaw is List) {
      for (final item in programRaw) {
        final session = Session.tryParse(item);
        if (session != null) sessions.add(session);
      }
    }

    return EventItem(
      id: _uniqueId('evento-${_slug(name)}-${_slug(rawDate)}', usedIds),
      name: name,
      place: place,
      rawDate: rawDate,
      date: date,
      timeLabel: rawTime.isEmpty ? null : formatTimeLabel(rawTime),
      hour: parsedTime?.hour,
      minute: parsedTime?.minute,
      description: description,
      sessions: List.unmodifiable(sessions),
      cover: _text(raw['portada'] ?? raw['imagen'] ?? raw['cover']),
      modality: _text(raw['modalidad'] ?? raw['modality']),
      game: _text(raw['juego'] ?? raw['game']),
      slots: _int(raw['cupos'] ?? raw['slots']),
      registered: _int(raw['inscritos'] ?? raw['registered']),
      window: RegistrationWindow.parse(raw['inscripciones'] ?? raw['registration']),
      closesOn: parseLooseDate(_text(raw['cierre_inscripcion'] ?? raw['closes'])),
      registrationOpensAt: DateTime.tryParse(_text(raw['inscripciones_desde']))?.toLocal(),
      registrationClosesAt: DateTime.tryParse(_text(raw['inscripciones_hasta']))?.toLocal(),
      kickoffAt: DateTime.tryParse(_text(raw['arranque']))?.toLocal(),
      prize: _text(raw['premio'] ?? raw['prize']),
      fee: _text(raw['costo'] ?? raw['fee']),
      rules: _strings(raw['reglas'] ?? raw['rules']),
      webLinks: WebLink.parseList(raw['secciones']),
    );
  }
}

class Photo {
  const Photo({
    required this.id,
    required this.asset,
    required this.caption,
    required this.albumId,
    String? thumb,
    this.download = '',
    this.ref = 0,
  }) : _thumb = thumb;

  final String id;

  /// Id de la foto en el servidor (para reaccionar); 0 en fotos sin reacciones (banners, assets).
  final int ref;

  /// Imagen completa: asset incluido o URL del servidor.
  final String asset;
  final String caption;
  final String albumId;
  final String? _thumb;

  /// Descarga individual en alta calidad (JPG) que entrega el servidor; vacío en fotos incluidas en la app.
  final String download;

  /// Miniatura para grillas (la API entrega una WebP de 640 px); si no hay, la imagen completa.
  String get thumb => (_thumb ?? '').isEmpty ? asset : _thumb!;

  static Photo? tryParse(Object? raw, String albumId, Set<String> usedIds, int index) {
    if (raw is String) {
      final asset = raw.trim();
      if (asset.isEmpty) return null;
      return Photo(
        id: _uniqueId('$albumId/foto-$index', usedIds),
        asset: asset,
        caption: '',
        albumId: albumId,
      );
    }
    if (raw is! Map) return null;

    final asset = _text(
      raw['archivo'] ?? raw['asset'] ?? raw['imagen'] ?? raw['src'] ?? raw['url'],
    );
    if (asset.isEmpty) return null;

    final caption = _text(
      raw['descripcion'] ?? raw['description'] ?? raw['titulo'] ?? raw['caption'],
    );

    return Photo(
      id: _uniqueId('$albumId/foto-$index', usedIds),
      asset: asset,
      caption: caption,
      albumId: albumId,
      thumb: _text(raw['miniatura'] ?? raw['thumb']),
      download: _text(raw['descarga']),
      ref: _int(raw['ref']) ?? 0,
    );
  }
}

class Album {
  const Album({required this.id, required this.name, required this.photos});

  final String id;
  final String name;
  final List<Photo> photos;

  Photo? get cover => photos.isEmpty ? null : photos.first;

  static Album? tryParse(Object? raw, Set<String> usedIds) {
    if (raw is String) {
      final name = raw.trim();
      if (name.isEmpty) return null;
      final id = _uniqueId('album-${_slug(name)}', usedIds);
      return Album(id: id, name: name, photos: const []);
    }
    if (raw is! Map) return null;

    final name = _text(raw['nombre'] ?? raw['name'] ?? raw['titulo'] ?? raw['title']);
    final photosRaw = raw['fotos'] ?? raw['photos'] ?? raw['imagenes'] ?? raw['images'];
    if (name.isEmpty && photosRaw is! List) return null;

    final albumName = name.isEmpty ? 'Álbum sin título' : name;
    final id = _uniqueId('album-${_slug(albumName)}', usedIds);

    final photoIds = <String>{};
    final photos = <Photo>[];
    if (photosRaw is List) {
      for (var i = 0; i < photosRaw.length; i++) {
        final photo = Photo.tryParse(photosRaw[i], id, photoIds, i + 1);
        if (photo != null) photos.add(photo);
      }
    }

    return Album(id: id, name: albumName, photos: List.unmodifiable(photos));
  }
}


// ---------------------------------------------------------------------------
// Marca y portada
// ---------------------------------------------------------------------------

class CommunityLink {
  const CommunityLink({required this.network, required this.label, required this.url});

  /// whatsapp | facebook | telegram | tiktok | instagram | youtube | web
  final String network;
  final String label;
  final String url;

  static CommunityLink? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final url = _text(raw['url'] ?? raw['enlace']);
    if (url.isEmpty) return null;
    final network = _text(raw['red'] ?? raw['network']).toLowerCase();
    return CommunityLink(
      network: network.isEmpty ? 'web' : network,
      label: _text(raw['nombre'] ?? raw['label']).isEmpty
          ? (network.isEmpty ? 'Web' : network[0].toUpperCase() + network.substring(1))
          : _text(raw['nombre'] ?? raw['label']),
      url: url,
    );
  }
}

class Brand {
  const Brand({
    this.welcome = 'Bienvenidos a Runa Fire',
    this.tagline = 'Organizadores de eventos e-sport',
    this.origin = 'Nacido orgullosamente en la Amazonía',
    this.region = 'Amazonía ecuatoriana',
    this.community = const [],
    this.supportHours = '',
  });

  final String welcome;
  final String tagline;
  final String origin;
  final String region;
  final List<CommunityLink> community;
  final String supportHours;

  static Brand fromJson(Object? raw) {
    if (raw is! Map) return const Brand();
    const fallback = Brand();
    String pick(Object? value, String alt) {
      final text = _text(value);
      return text.isEmpty ? alt : text;
    }

    return Brand(
      welcome: pick(raw['bienvenida'], fallback.welcome),
      tagline: pick(raw['lema'], fallback.tagline),
      origin: pick(raw['origen'], fallback.origin),
      region: pick(raw['region'], fallback.region),
      supportHours: _text(raw['horario_soporte']),
      community: _list(raw['comunidad'])
          .map(CommunityLink.tryParse)
          .whereType<CommunityLink>()
          .toList(growable: false),
    );
  }
}

// ---------------------------------------------------------------------------
// Noticias
// ---------------------------------------------------------------------------

class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.body,
    required this.image,
    required this.tag,
    required this.date,
    required this.rawDate,
  });

  final String id;
  final String title;
  final String summary;
  final String body;
  final String image;
  final String tag;
  final DateTime? date;
  final String rawDate;

  String get dateLabel => date != null ? formatLongDate(date!) : rawDate;

  static NewsItem? tryParse(Object? raw, Set<String> usedIds) {
    if (raw is! Map) return null;
    final title = _text(raw['titulo'] ?? raw['title']);
    if (title.isEmpty) return null;
    final rawDate = _text(raw['fecha'] ?? raw['date']);
    final body = _text(raw['cuerpo'] ?? raw['body'] ?? raw['contenido']);
    final summary = _text(raw['resumen'] ?? raw['summary']);
    return NewsItem(
      id: _uniqueId('noticia-${_slug(title)}', usedIds),
      title: title,
      summary: summary.isEmpty ? body : summary,
      body: body.isEmpty ? summary : body,
      image: _text(raw['imagen'] ?? raw['image']),
      tag: _text(raw['etiqueta'] ?? raw['tag']),
      date: parseLooseDate(rawDate),
      rawDate: rawDate,
    );
  }
}

// ---------------------------------------------------------------------------
// Resultados
// ---------------------------------------------------------------------------

class Standing {
  const Standing({
    required this.position,
    required this.team,
    required this.kills,
    required this.points,
    this.canton = '',
    this.banner = '',
  });

  final int position;
  final String team;
  final int kills;
  final int points;
  final String canton;

  /// Banner (póster) oficial de la escuadra; se abre en grande al tocar su lugar del podio.
  final String banner;

  static Standing? tryParse(Object? raw, int index) {
    if (raw is! Map) return null;
    final team = _text(raw['escuadra'] ?? raw['equipo'] ?? raw['team']);
    if (team.isEmpty) return null;
    return Standing(
      position: _int(raw['pos'] ?? raw['posicion']) ?? index + 1,
      team: team,
      kills: _int(raw['kills'] ?? raw['bajas']) ?? 0,
      points: _int(raw['puntos'] ?? raw['points']) ?? 0,
      canton: _text(raw['canton'] ?? raw['origen']),
      banner: _text(raw['banner']),
    );
  }
}

class ResultItem {
  const ResultItem({
    required this.id,
    required this.event,
    required this.date,
    required this.rawDate,
    required this.cover,
    required this.summary,
    required this.mvp,
    required this.standings,
    this.matches = 0,
    this.squadCount,
    this.killCount,
    this.webLinks = const [],
  });

  /// Páginas de la edición en la web: cronograma, partidas, clasificación, ganadores…
  final List<WebLink> webLinks;

  final String id;
  final String event;
  final DateTime? date;
  final String rawDate;
  final String cover;
  final String summary;
  final String mvp;
  final int matches;
  final List<Standing> standings;

  Standing? get champion => standings.isEmpty ? null : standings.first;

  String get dateLabel => date != null ? formatLongDate(date!) : rawDate;

  /// Escuadras y bajas de toda la edición (las envía el servidor); si no, lo que muestra el podio.
  final int? squadCount;
  final int? killCount;

  int get totalKills => killCount ?? standings.fold(0, (sum, row) => sum + row.kills);

  int get totalSquads => squadCount ?? standings.length;

  static ResultItem? tryParse(Object? raw, Set<String> usedIds) {
    if (raw is! Map) return null;
    final event = _text(raw['evento'] ?? raw['event'] ?? raw['nombre']);
    if (event.isEmpty) return null;
    final rawDate = _text(raw['fecha'] ?? raw['date']);
    final rows = _list(raw['tabla'] ?? raw['standings']);
    final standings = <Standing>[];
    for (var i = 0; i < rows.length; i++) {
      final row = Standing.tryParse(rows[i], i);
      if (row != null) standings.add(row);
    }
    standings.sort((a, b) => a.position.compareTo(b.position));
    return ResultItem(
      id: _uniqueId('resultado-${_slug(event)}', usedIds),
      event: event,
      date: parseLooseDate(rawDate),
      rawDate: rawDate,
      cover: _text(raw['portada'] ?? raw['imagen']),
      summary: _text(raw['resumen'] ?? raw['summary']),
      mvp: _text(raw['mvp']),
      matches: _int(raw['partidas']) ?? 0,
      squadCount: _int(raw['escuadras']),
      killCount: _int(raw['bajas']),
      standings: List.unmodifiable(standings),
      webLinks: WebLink.parseList(raw['secciones']),
    );
  }
}

// ---------------------------------------------------------------------------
// Notificaciones
// ---------------------------------------------------------------------------

enum NoticeKind {
  credentials,
  validation,
  schedule,
  result,
  news,
  general;

  static NoticeKind parse(Object? raw) {
    switch (_text(raw).toLowerCase()) {
      case 'credenciales':
      case 'sala':
        return NoticeKind.credentials;
      case 'validacion':
      case 'validación':
      case 'inscripcion':
      case 'inscripción':
        return NoticeKind.validation;
      case 'cronograma':
      case 'horario':
        return NoticeKind.schedule;
      case 'resultado':
      case 'resultados':
        return NoticeKind.result;
      case 'noticia':
      case 'noticias':
        return NoticeKind.news;
      default:
        return NoticeKind.general;
    }
  }
}

class AppNotice {
  const AppNotice({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.at,
    required this.rawDate,
    this.highlight = false,
  });

  final String id;
  final NoticeKind kind;
  final String title;
  final String message;
  final DateTime? at;
  final String rawDate;
  /// Se muestra como aviso destacado en la portada.
  final bool highlight;

  static AppNotice? tryParse(Object? raw, Set<String> usedIds) {
    if (raw is! Map) return null;
    final title = _text(raw['titulo'] ?? raw['title']);
    if (title.isEmpty) return null;
    final rawDate = _text(raw['fecha'] ?? raw['date']);
    final rawTime = parseLooseTime(_text(raw['hora'] ?? raw['time']));
    final day = parseLooseDate(rawDate);
    final explicitId = _text(raw['id']);
    return AppNotice(
      id: _uniqueId(
        explicitId.isEmpty ? 'aviso-${_slug(title)}-${_slug(rawDate)}' : explicitId,
        usedIds,
      ),
      kind: NoticeKind.parse(raw['tipo'] ?? raw['kind']),
      title: title,
      message: _text(raw['mensaje'] ?? raw['message']),
      at: day == null
          ? null
          : DateTime(day.year, day.month, day.day, rawTime?.hour ?? 9, rawTime?.minute ?? 0),
      rawDate: rawDate,
      highlight: raw['destacado'] == true,
    );
  }
}

// ---------------------------------------------------------------------------
// Inscripciones
// ---------------------------------------------------------------------------

/// Etapas por las que pasa una inscripción, en orden.
enum RegistrationStage {
  submitted('enviada', 'Enviada', 'Recibimos los datos de tu escuadra.'),
  payment('pago', 'Pago verificado', 'En ediciones de pago: sube tu comprobante y la organización lo verifica.'),
  validating('validacion', 'En validación', 'Revisamos UID, nombres y requisitos.'),
  accepted('aceptada', 'Aceptada', 'Tu escuadra tiene cupo confirmado.'),
  credentials('credenciales', 'Salas asignadas', 'Recibes ID y clave de cada partida.'),
  competing('compitiendo', 'Compitiendo', 'Sigue tu cronograma y resultados.');

  const RegistrationStage(this.key, this.label, this.hint);

  final String key;
  final String label;
  final String hint;

  static RegistrationStage parse(Object? raw) {
    switch (_text(raw).toLowerCase()) {
      case 'validacion':
      case 'validación':
      case 'en_validacion':
      case 'en validación':
        return RegistrationStage.validating;
      case 'pago':
        return RegistrationStage.payment;
      case 'aceptada':
      case 'aprobada':
        return RegistrationStage.accepted;
      case 'credenciales':
      case 'salas':
        return RegistrationStage.credentials;
      case 'compitiendo':
      case 'en_juego':
        return RegistrationStage.competing;
      default:
        return RegistrationStage.submitted;
    }
  }
}

class StageLog {
  const StageLog({required this.stage, required this.rawDate, required this.note});

  final RegistrationStage stage;
  final String rawDate;
  final String note;

  static StageLog? tryParse(Object? raw) {
    if (raw is! Map) return null;
    return StageLog(
      stage: RegistrationStage.parse(raw['estado']),
      rawDate: _text(raw['fecha']),
      note: _text(raw['nota'] ?? raw['note']),
    );
  }
}

class ScheduleEntry {
  const ScheduleEntry({
    required this.date,
    required this.rawDate,
    required this.time,
    required this.activity,
    this.map = '',
    this.room = '',
  });

  final DateTime? date;
  final String rawDate;
  final String time;
  final String activity;
  final String map;
  final String room;

  String get dateLabel => date != null ? formatWeekdayDate(date!) : rawDate;

  static ScheduleEntry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final activity = _text(raw['actividad'] ?? raw['partida'] ?? raw['activity']);
    if (activity.isEmpty) return null;
    final rawDate = _text(raw['fecha']);
    final time = _text(raw['hora']);
    return ScheduleEntry(
      date: parseLooseDate(rawDate),
      rawDate: rawDate,
      time: time.isEmpty ? '' : formatTimeLabel(time),
      activity: activity,
      map: _text(raw['mapa'] ?? raw['map']),
      room: _text(raw['sala'] ?? raw['room']),
    );
  }
}

class Member {
  const Member({
    required this.name,
    required this.uid,
    required this.role,
    required this.verified,
    this.schedule = const [],
    this.hasPhoto = false,
  });

  final String name;
  final String uid;
  final String role;
  final bool verified;
  /// El integrante tiene su foto en la inscripción.
  final bool hasPhoto;
  /// Cronograma personal (duelos, turnos de check-in…).
  final List<ScheduleEntry> schedule;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Map<String, Object?> toJson() => {
        'nombre': name,
        'uid': uid,
        'rol': role,
        'verificado': verified,
        'foto': hasPhoto,
      };

  static Member? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final name = _text(raw['nombre'] ?? raw['name'] ?? raw['nick']);
    if (name.isEmpty) return null;
    return Member(
      name: name,
      uid: _text(raw['uid'] ?? raw['id_juego']),
      role: _text(raw['rol'] ?? raw['role']),
      verified: raw['verificado'] == true,
      hasPhoto: raw['foto'] == true,
      schedule: _list(raw['cronograma'])
          .map(ScheduleEntry.tryParse)
          .whereType<ScheduleEntry>()
          .toList(growable: false),
    );
  }
}

class MatchCredential {
  const MatchCredential({
    required this.match,
    required this.roomId,
    required this.password,
    required this.time,
    required this.map,
    required this.published,
  });

  final String match;
  final String roomId;
  final String password;
  final String time;
  final String map;
  /// Si el organizador ya publicó la sala. Si no, la app muestra «pendiente».
  final bool published;

  static MatchCredential? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final match = _text(raw['partida'] ?? raw['match']);
    if (match.isEmpty) return null;
    final roomId = _text(raw['sala'] ?? raw['room']);
    final password = _text(raw['clave'] ?? raw['password']);
    final time = _text(raw['hora']);
    return MatchCredential(
      match: match,
      roomId: roomId,
      password: password,
      time: time.isEmpty ? '' : formatTimeLabel(time),
      map: _text(raw['mapa']),
      published: raw['publicada'] == true && roomId.isNotEmpty,
    );
  }
}

/// Un comprobante (o pago registrado por la organización) del historial de pago.
class PaymentRecord {
  const PaymentRecord({
    required this.status,
    required this.statusLabel,
    this.amount = '',
    this.reference = '',
    this.method = '',
    this.sentAt,
    this.note = '',
  });

  /// submitted · verified · rejected · replaced
  final String status;
  final String statusLabel;
  final String amount;
  final String reference;
  final String method;
  final DateTime? sentAt;

  /// Motivo cuando el comprobante fue rechazado.
  final String note;

  Map<String, Object?> toJson() => {
        'estado': status,
        'estado_texto': statusLabel,
        'monto': amount,
        'referencia': reference,
        'metodo': method,
        if (sentAt != null) 'enviado': sentAt!.toIso8601String(),
        'nota': note,
      };

  static PaymentRecord? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final status = _text(raw['estado']);
    if (status.isEmpty) return null;
    return PaymentRecord(
      status: status,
      statusLabel: _text(raw['estado_texto']),
      amount: _text(raw['monto']),
      reference: _text(raw['referencia']),
      method: _text(raw['metodo']),
      sentAt: DateTime.tryParse(_text(raw['enviado']))?.toLocal(),
      note: _text(raw['nota']),
    );
  }
}

/// Pago de la inscripción en ediciones de pago: estado, monto, instrucciones y comprobantes enviados.
class PaymentInfo {
  const PaymentInfo({
    required this.status,
    required this.statusLabel,
    this.amount = '',
    this.instructions = '',
    this.canUpload = false,
    this.history = const [],
  });

  /// pending · submitted · verified · rejected
  final String status;
  final String statusLabel;
  final String amount;
  final String instructions;
  final bool canUpload;
  final List<PaymentRecord> history;

  bool get verified => status == 'verified';
  bool get inReview => status == 'submitted';
  bool get rejected => status == 'rejected';

  /// Último motivo de rechazo, para mostrarlo junto al botón de reenviar.
  String get rejectionNote => history.firstWhere((h) => h.status == 'rejected', orElse: () => const PaymentRecord(status: '', statusLabel: '')).note;

  Map<String, Object?> toJson() => {
        'estado': status,
        'estado_texto': statusLabel,
        'monto': amount,
        'instrucciones': instructions,
        'puede_subir': canUpload,
        'historial': history.map((h) => h.toJson()).toList(),
      };

  static PaymentInfo? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final status = _text(raw['estado']);
    if (status.isEmpty) return null;
    return PaymentInfo(
      status: status,
      statusLabel: _text(raw['estado_texto']),
      amount: _text(raw['monto']),
      instructions: _text(raw['instrucciones']),
      canUpload: raw['puede_subir'] == true,
      history: _list(raw['historial']).map(PaymentRecord.tryParse).whereType<PaymentRecord>().toList(growable: false),
    );
  }
}

class Registration {
  const Registration({
    required this.code,
    required this.team,
    required this.eventName,
    required this.stage,
    required this.members,
    this.eventId = '',
    this.captainPhone = '',
    this.canton = '',
    this.history = const [],
    this.credentials = const [],
    this.schedule = const [],
    this.local = false,
    this.observation = '',
    this.payment,
  });

  final String code;
  final String team;
  final String eventId;
  final String eventName;
  final String captainPhone;
  final String canton;
  final RegistrationStage stage;
  final List<Member> members;
  final List<StageLog> history;
  final List<MatchCredential> credentials;
  final List<ScheduleEntry> schedule;
  /// Inscripción creada en este teléfono y aún no sincronizada con la API.
  final bool local;
  /// Observación del organizador (p. ej. «falta UID del suplente»).
  final String observation;

  /// Pago de la inscripción (null en ediciones gratuitas).
  final PaymentInfo? payment;

  /// Etapas que recorre esta inscripción: el pago solo aparece en ediciones de pago.
  List<RegistrationStage> get stages => [
        for (final stage in RegistrationStage.values)
          if (stage != RegistrationStage.payment || payment != null) stage,
      ];

  /// Posición de la etapa actual dentro de [stages].
  int get stageStep {
    final index = stages.indexOf(stage);
    return index < 0 ? 0 : index;
  }

  double get progress => (stageStep + 1) / stages.length;

  int get verifiedCount => members.where((m) => m.verified).length;

  Map<String, Object?> toJson() => {
        'codigo': code,
        'escuadra': team,
        'evento_id': eventId,
        'evento': eventName,
        'telefono': captainPhone,
        'canton': canton,
        'estado': stage.key,
        'historial': history
            .map((log) => {'estado': log.stage.key, 'fecha': log.rawDate, 'nota': log.note})
            .toList(),
        'integrantes': members.map((m) => m.toJson()).toList(),
        'local': local,
        if (observation.isNotEmpty) 'observacion': observation,
        if (payment != null) 'pago': payment!.toJson(),
        if (schedule.isNotEmpty)
          'cronograma': schedule
              .map((s) => {'fecha': s.rawDate, 'hora': s.time, 'actividad': s.activity, 'sala': s.room, 'mapa': s.map})
              .toList(),
      };

  static Registration? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final team = _text(raw['escuadra'] ?? raw['team']);
    if (team.isEmpty) return null;
    return Registration(
      code: _text(raw['codigo'] ?? raw['code']),
      team: team,
      eventId: _text(raw['evento_id']),
      eventName: _text(raw['evento'] ?? raw['event']),
      captainPhone: _text(raw['telefono']),
      canton: _text(raw['canton']),
      stage: RegistrationStage.parse(raw['estado']),
      observation: _text(raw['observacion']),
      local: raw['local'] == true,
      payment: PaymentInfo.tryParse(raw['pago']),
      members: _list(raw['integrantes']).map(Member.tryParse).whereType<Member>().toList(growable: false),
      history: _list(raw['historial']).map(StageLog.tryParse).whereType<StageLog>().toList(growable: false),
      credentials: _list(raw['credenciales'])
          .map(MatchCredential.tryParse)
          .whereType<MatchCredential>()
          .toList(growable: false),
      schedule: _list(raw['cronograma'])
          .map(ScheduleEntry.tryParse)
          .whereType<ScheduleEntry>()
          .toList(growable: false),
    );
  }
}

// ---------------------------------------------------------------------------
// Soporte
// ---------------------------------------------------------------------------

class Faq {
  const Faq({required this.question, required this.answer});

  final String question;
  final String answer;

  static Faq? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final question = _text(raw['pregunta'] ?? raw['question']);
    final answer = _text(raw['respuesta'] ?? raw['answer']);
    if (question.isEmpty || answer.isEmpty) return null;
    return Faq(question: question, answer: answer);
  }
}

class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.fromUser,
    required this.at,
    this.automatic = false,
  });

  final String text;
  final bool fromUser;
  final DateTime at;
  final bool automatic;

  Map<String, Object?> toJson() => {
        'texto': text,
        'usuario': fromUser,
        'hora': at.millisecondsSinceEpoch,
        'auto': automatic,
      };

  /// Mensaje del chat de soporte del servidor (`/yo/mensajes`).
  static ChatMessage? fromServer(Object? raw) {
    if (raw is! Map) return null;
    final text = _text(raw['texto']);
    if (text.isEmpty) return null;
    return ChatMessage(
      text: text,
      fromUser: raw['de_organizacion'] != true,
      at: DateTime.tryParse(_text(raw['fecha']))?.toLocal() ?? DateTime.now(),
    );
  }

  static ChatMessage? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final text = _text(raw['texto']);
    if (text.isEmpty) return null;
    return ChatMessage(
      text: text,
      fromUser: raw['usuario'] == true,
      at: DateTime.fromMillisecondsSinceEpoch(_int(raw['hora']) ?? 0),
      automatic: raw['auto'] == true,
    );
  }
}

// ---------------------------------------------------------------------------
// Contenido completo
// ---------------------------------------------------------------------------

class Content {
  const Content({
    this.introduction = '',
    this.project = '',
    this.events = const [],
    this.albums = const [],
    this.brand = const Brand(),
    this.news = const [],
    this.results = const [],
    this.notices = const [],
    this.faqs = const [],
    this.demoRegistration,
  });

  final String introduction;
  final String project;
  final List<EventItem> events;
  final List<Album> albums;
  final Brand brand;
  final List<NewsItem> news;
  final List<ResultItem> results;
  final List<AppNotice> notices;
  final List<Faq> faqs;
  /// Inscripción de ejemplo asociada a la cuenta de demostración, hasta
  /// que la API entregue la real.
  final Registration? demoRegistration;

  bool get isEmpty =>
      introduction.isEmpty &&
      project.isEmpty &&
      events.isEmpty &&
      albums.isEmpty &&
      news.isEmpty &&
      results.isEmpty;

  int get photoCount => albums.fold(0, (total, album) => total + album.photos.length);

  List<EventItem> get upcoming =>
      events.where((event) => !event.isPast).toList(growable: false);

  List<EventItem> get openForRegistration =>
      events.where((event) => event.registrationOpen).toList(growable: false);

  List<EventItem> get past {
    final items = events.where((event) => event.isPast).toList();
    items.sort((a, b) {
      final left = a.date;
      final right = b.date;
      if (left == null && right == null) return a.name.compareTo(b.name);
      if (left == null) return 1;
      if (right == null) return -1;
      return right.compareTo(left);
    });
    return items;
  }

  EventItem? get nextEvent {
    final items = upcoming;
    if (items.isEmpty) return null;
    final dated = items.where((event) => event.date != null).toList();
    if (dated.isNotEmpty) return dated.first;
    return items.first;
  }

  List<Photo> get allPhotos =>
      albums.expand((album) => album.photos).toList(growable: false);

  Album? albumById(String id) {
    for (final album in albums) {
      if (album.id == id) return album;
    }
    return null;
  }

  EventItem? eventById(String id) {
    for (final event in events) {
      if (event.id == id) return event;
    }
    return null;
  }

  static Content fromJson(Object? raw) {
    if (raw is! Map) return const Content();

    final introduction =
        _text(raw['introduccion'] ?? raw['introduction'] ?? raw['intro']);
    final project = _text(raw['proyecto'] ?? raw['project'] ?? raw['about']);

    final eventsRaw = raw['eventos'] ?? raw['events'] ?? raw['agenda'];
    final eventIds = <String>{};
    final events = <EventItem>[];
    if (eventsRaw is List) {
      for (final item in eventsRaw) {
        final event = EventItem.tryParse(item, eventIds);
        if (event != null) events.add(event);
      }
    }
    events.sort((a, b) {
      final left = a.date;
      final right = b.date;
      if (left == null && right == null) return a.name.compareTo(b.name);
      if (left == null) return 1;
      if (right == null) return -1;
      return left.compareTo(right);
    });

    final albumsRaw = raw['albumes'] ?? raw['albums'] ?? raw['galeria'] ?? raw['gallery'];
    final albumIds = <String>{};
    final albums = <Album>[];
    if (albumsRaw is List) {
      for (final item in albumsRaw) {
        final album = Album.tryParse(item, albumIds);
        if (album != null) albums.add(album);
      }
    }

    final newsIds = <String>{};
    final news = _list(raw['noticias'] ?? raw['news'])
        .map((item) => NewsItem.tryParse(item, newsIds))
        .whereType<NewsItem>()
        .toList()
      ..sort((a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)));

    final resultIds = <String>{};
    final results = _list(raw['resultados'] ?? raw['results'])
        .map((item) => ResultItem.tryParse(item, resultIds))
        .whereType<ResultItem>()
        .toList()
      ..sort((a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)));

    final noticeIds = <String>{};
    final notices = _list(raw['notificaciones'] ?? raw['notices'])
        .map((item) => AppNotice.tryParse(item, noticeIds))
        .whereType<AppNotice>()
        .toList()
      ..sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));

    final support = raw['soporte'];
    final faqs = support is Map
        ? _list(support['faq']).map(Faq.tryParse).whereType<Faq>().toList(growable: false)
        : const <Faq>[];

    return Content(
      introduction: introduction,
      project: project,
      events: List.unmodifiable(events),
      albums: List.unmodifiable(albums),
      brand: Brand.fromJson(raw['marca'] ?? raw['brand']),
      news: List.unmodifiable(news),
      results: List.unmodifiable(results),
      notices: List.unmodifiable(notices),
      faqs: faqs,
      demoRegistration: Registration.tryParse(raw['inscripcion_demo']),
    );
  }

  static Content? decode(String? payload) {
    if (payload == null || payload.trim().isEmpty) return null;
    try {
      return fromJson(jsonDecode(payload));
    } catch (_) {
      return null;
    }
  }

  static Content fromPayloadOrEmpty(String? payload) => decode(payload) ?? const Content();
}
