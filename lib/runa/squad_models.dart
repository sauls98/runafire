/// Escuadras armadas en la app (API privada `/escuadras`).
library;

String _s(Object? v) => v == null ? '' : v.toString();

class SquadMemberInfo {
  const SquadMemberInfo({
    required this.playerId,
    required this.nickname,
    required this.uid,
    required this.role,
    required this.status,
    required this.statusLabel,
    required this.dataComplete,
    required this.isMe,
    this.photo,
    this.hasPlayerPhoto = false,
    this.replacesId,
  });

  /// Invitación de reemplazo: id del jugador al que este reemplazaría al aceptar.
  final int? replacesId;

  final int playerId;
  final String nickname;
  final String uid;
  final String role;

  /// invited · accepted · declined
  final String status;
  final String statusLabel;
  final bool dataComplete;
  final bool isMe;
  final String? photo;

  /// Subió su foto de jugador (opcional desde la inscripción rápida).
  final bool hasPlayerPhoto;

  bool get isCaptain => role == 'captain';
  bool get accepted => status == 'accepted';
  bool get invited => status == 'invited';

  factory SquadMemberInfo.fromJson(Map<String, Object?> raw) => SquadMemberInfo(
        playerId: (raw['jugador_id'] as num?)?.toInt() ?? 0,
        nickname: _s(raw['apodo']),
        uid: _s(raw['uid']),
        role: _s(raw['rol']),
        status: _s(raw['estado']),
        statusLabel: _s(raw['estado_texto']),
        dataComplete: raw['datos_completos'] == true,
        isMe: raw['soy_yo'] == true,
        photo: raw['foto'] is String ? raw['foto'] as String : null,
        hasPlayerPhoto: raw['tiene_foto'] == true,
        replacesId: (raw['reemplaza_a'] as num?)?.toInt(),
      );
}

/// Lugar reservado para un jugador que aún no tiene la app: le llega la invitación al entrar con su ID.
class PendingInviteInfo {
  const PendingInviteInfo({required this.id, required this.nickname, required this.uid, required this.label});

  final int id;
  final String nickname;
  final String uid;
  final String label;

  factory PendingInviteInfo.fromJson(Map<String, Object?> raw) => PendingInviteInfo(
        id: (raw['id'] as num?)?.toInt() ?? 0,
        nickname: _s(raw['apodo']),
        uid: _s(raw['uid']),
        label: _s(raw['estado_texto']),
      );
}

class SquadInfo {
  const SquadInfo({
    this.pending = const [],
    required this.id,
    required this.name,
    required this.status,
    required this.amCaptain,
    required this.slots,
    required this.accepted,
    required this.complete,
    required this.readyToRegister,
    required this.canInvite,
    required this.members,
    this.canRename = false,
    this.captainName = '',
    this.trackingCode,
    this.banner,
    this.changes,
  });

  /// Reemplazos de una escuadra ya inscrita (null mientras se arma).
  final SquadChanges? changes;

  /// Banner oficial de la escuadra (null hasta que la inscripción tiene equipo).
  final SquadBanner? banner;

  final int id;
  final String name;

  /// forming · registered
  final String status;
  final bool amCaptain;
  final int slots;
  final int accepted;
  final bool complete;
  final bool readyToRegister;
  final bool canInvite;

  /// El capitán puede cambiar el nombre (en formación, inscrita o aprobada).
  final bool canRename;
  final List<SquadMemberInfo> members;
  final List<PendingInviteInfo> pending;
  final String captainName;
  final String? trackingCode;

  bool get registered => status == 'registered';

  factory SquadInfo.fromJson(Map<String, Object?> raw) {
    final registration = raw['inscripcion'];
    return SquadInfo(
      id: (raw['id'] as num?)?.toInt() ?? 0,
      name: _s(raw['nombre']),
      status: _s(raw['estado']),
      amCaptain: raw['soy_capitan'] == true,
      slots: (raw['lugares'] as num?)?.toInt() ?? 4,
      accepted: (raw['aceptados'] as num?)?.toInt() ?? 0,
      complete: raw['completa'] == true,
      readyToRegister: raw['lista_para_inscribir'] == true,
      canInvite: raw['puede_invitar'] == true,
      canRename: raw['puede_renombrar'] == true,
      captainName: _s(raw['capitan']),
      trackingCode: registration is Map ? _s(registration['codigo']) : null,
      changes: raw['cambios'] is Map ? SquadChanges.fromJson((raw['cambios'] as Map).cast<String, Object?>()) : null,
      banner: raw['banner'] is Map ? SquadBanner.fromJson((raw['banner'] as Map).cast<String, Object?>()) : null,
      members: [
        for (final m in (raw['integrantes'] is List ? raw['integrantes'] as List : const []).whereType<Map>())
          SquadMemberInfo.fromJson(m.cast<String, Object?>()),
      ],
      pending: [
        for (final p in (raw['pendientes'] is List ? raw['pendientes'] as List : const []).whereType<Map>())
          PendingInviteInfo.fromJson(p.cast<String, Object?>()),
      ],
    );
  }

  /// Lugares que aún se pueden llenar (aceptados, invitados y reservados ocupan lugar).
  int get freeSlots {
    final taken = members.where((m) => m.accepted || m.invited).length + pending.length;
    return (slots - taken).clamp(0, slots);
  }
}

/// Ya inscrita y en revisión, el capitán puede reemplazar hasta [max] jugadores (el nuevo debe aceptar).
class SquadChanges {
  const SquadChanges({this.used = 0, this.max = 2, this.left = 0, this.canChange = false, this.waiting = false, this.note = ''});

  final int used;
  final int max;
  final int left;
  final bool canChange;
  final bool waiting;
  final String note;

  /// Sin tope práctico de cambios (el servidor manda un máximo alto): no se muestra el contador.
  bool get unlimited => max >= 50;

  factory SquadChanges.fromJson(Map<String, Object?> raw) => SquadChanges(
        used: (raw['usados'] as num?)?.toInt() ?? 0,
        max: (raw['maximo'] as num?)?.toInt() ?? 2,
        left: (raw['disponibles'] as num?)?.toInt() ?? 0,
        canChange: raw['puede'] == true,
        waiting: raw['en_espera'] == true,
        note: _s(raw['nota']),
      );
}

/// Banner oficial: pendiente → esperando_fotos (el capitán envía fotos) → en_proceso → publicado.
class SquadBanner {
  const SquadBanner({required this.state, this.image, this.fullImage, this.uploadLink});

  final String state;
  final String? image;
  final String? fullImage;
  final String? uploadLink;

  bool get published => state == 'publicado' && (image ?? '').isNotEmpty;

  factory SquadBanner.fromJson(Map<String, Object?> raw) {
    String? opt(Object? v) => v is String && v.isNotEmpty ? v : null;
    return SquadBanner(state: _s(raw['estado']), image: opt(raw['imagen']), fullImage: opt(raw['imagen_completa']), uploadLink: opt(raw['enlace_fotos']));
  }
}

/// Jugador de ediciones anteriores que aún no tiene la app (se le reserva el lugar por su ID).
class PastPlayerHit {
  const PastPlayerHit({required this.ref, required this.nickname, required this.uid, this.squad = ''});

  final int ref;
  final String nickname;
  final String uid;
  final String squad;

  factory PastPlayerHit.fromJson(Map<String, Object?> raw) => PastPlayerHit(
        ref: (raw['ref'] as num?)?.toInt() ?? 0,
        nickname: _s(raw['apodo']),
        uid: _s(raw['uid']),
        squad: _s(raw['escuadra']),
      );
}

class PlayerSearchResult {
  const PlayerSearchResult({this.players = const [], this.withoutApp = const []});

  final List<PlayerHit> players;
  final List<PastPlayerHit> withoutApp;

  bool get isEmpty => players.isEmpty && withoutApp.isEmpty;

  factory PlayerSearchResult.fromJson(Map<String, Object?> raw) => PlayerSearchResult(
        players: [
          for (final m in (raw['jugadores'] is List ? raw['jugadores'] as List : const []).whereType<Map>())
            PlayerHit.fromJson(m.cast<String, Object?>()),
        ],
        withoutApp: [
          for (final m in (raw['sin_app'] is List ? raw['sin_app'] as List : const []).whereType<Map>())
            PastPlayerHit.fromJson(m.cast<String, Object?>()),
        ],
      );
}

class InviteResult {
  const InviteResult({required this.squad, this.added = 1, this.warnings = const []});

  final SquadInfo squad;
  final int added;
  final List<String> warnings;

  factory InviteResult.fromJson(Map<String, Object?> raw) => InviteResult(
        squad: SquadInfo.fromJson(raw['escuadra'] is Map ? (raw['escuadra'] as Map).cast<String, Object?>() : const {}),
        added: (raw['agregados'] as num?)?.toInt() ?? 1,
        warnings: [for (final w in (raw['avisos'] is List ? raw['avisos'] as List : const [])) w.toString()],
      );
}

class PreviousSquadMember {
  const PreviousSquadMember({required this.nickname, required this.uid, required this.isMe, required this.hasApp});

  final String nickname;
  final String uid;
  final bool isMe;
  final bool hasApp;
}

/// Escuadra con la que ya me inscribí en otra edición: se vuelve a armar con un toque.
class PreviousSquad {
  const PreviousSquad({required this.registrationId, required this.name, required this.tournament, required this.members});

  final int registrationId;
  final String name;
  final String tournament;
  final List<PreviousSquadMember> members;

  factory PreviousSquad.fromJson(Map<String, Object?> raw) => PreviousSquad(
        registrationId: (raw['id'] as num?)?.toInt() ?? 0,
        name: _s(raw['nombre']),
        tournament: _s(raw['torneo']),
        members: [
          for (final m in (raw['integrantes'] is List ? raw['integrantes'] as List : const []).whereType<Map>())
            PreviousSquadMember(nickname: _s(m['apodo']), uid: _s(m['uid']), isMe: m['soy_yo'] == true, hasApp: m['tiene_app'] == true),
        ],
      );
}

class SquadOverview {
  const SquadOverview({
    required this.squads,
    required this.invitations,
    required this.myDataComplete,
    required this.myMissing,
    required this.slots,
  });

  final List<SquadInfo> squads;
  final List<SquadInfo> invitations;
  final bool myDataComplete;
  final List<String> myMissing;
  final int slots;

  SquadInfo? get forming {
    for (final squad in squads) {
      if (!squad.registered) return squad;
    }
    return null;
  }

  factory SquadOverview.fromJson(Map<String, Object?> raw) => SquadOverview(
        squads: [
          for (final s in (raw['escuadras'] is List ? raw['escuadras'] as List : const []).whereType<Map>())
            SquadInfo.fromJson(s.cast<String, Object?>()),
        ],
        invitations: [
          for (final s in (raw['invitaciones'] is List ? raw['invitaciones'] as List : const []).whereType<Map>())
            SquadInfo.fromJson(s.cast<String, Object?>()),
        ],
        myDataComplete: raw['mis_datos_completos'] == true,
        myMissing: [for (final m in (raw['me_faltan'] is List ? raw['me_faltan'] as List : const [])) m.toString()],
        slots: (raw['lugares'] as num?)?.toInt() ?? 4,
      );
}

class PlayerHit {
  const PlayerHit({required this.id, required this.nickname, required this.uid, this.photo, this.canton = ''});

  final int id;
  final String nickname;
  final String uid;
  final String? photo;
  final String canton;

  factory PlayerHit.fromJson(Map<String, Object?> raw) => PlayerHit(
        id: (raw['id'] as num?)?.toInt() ?? 0,
        nickname: _s(raw['apodo']),
        uid: _s(raw['uid']),
        photo: raw['foto'] is String ? raw['foto'] as String : null,
        canton: _s(raw['canton']),
      );
}

class CantonOption {
  const CantonOption({required this.id, required this.name});

  final int id;
  final String name;
}

class RegistrationWindowInfo {
  const RegistrationWindowInfo({
    required this.open,
    required this.state,
    required this.tournament,
    required this.cantons,
    this.until,
    this.paymentRequired = false,
    this.fee = '',
    this.paymentInstructions = '',
    this.locationRequired = true,
  });

  final bool open;

  /// La edición exige GPS dentro de la provincia. false: basta elegir el cantón que se representa.
  final bool locationRequired;
  final String state;
  final String tournament;
  final List<CantonOption> cantons;
  final DateTime? until;

  /// La edición cobra la inscripción: tras inscribirse se sube el comprobante.
  final bool paymentRequired;
  final String fee;
  final String paymentInstructions;

  factory RegistrationWindowInfo.fromJson(Map<String, Object?> raw) {
    final payment = raw['pago'] is Map ? (raw['pago'] as Map).cast<String, Object?>() : const <String, Object?>{};
    return RegistrationWindowInfo(
        paymentRequired: payment['requerido'] == true,
        fee: _s(payment['monto']),
        paymentInstructions: _s(payment['instrucciones']),
        open: raw['abiertas'] == true,
        locationRequired: raw['ubicacion_requerida'] != false,
        state: _s(raw['estado']),
        tournament: _s(raw['torneo']),
        until: DateTime.tryParse(_s(raw['hasta']))?.toLocal(),
        cantons: [
          for (final c in (raw['cantones'] is List ? raw['cantones'] as List : const []).whereType<Map>())
            CantonOption(id: (c['id'] as num?)?.toInt() ?? 0, name: _s(c['canton'])),
        ],
      );
  }
}
