import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/squad_models.dart';

void main() {
  test('lee escuadras, invitaciones y la ventana de inscripción de la API', () {
    final overview = SquadOverview.fromJson({
      'mis_datos_completos': false,
      'me_faltan': ['cédula'],
      'lugares': 4,
      'escuadras': [
        {
          'id': 7,
          'nombre': 'Los Jaguares',
          'estado': 'forming',
          'soy_capitan': true,
          'lugares': 4,
          'aceptados': 2,
          'completa': false,
          'lista_para_inscribir': false,
          'puede_invitar': true,
          'integrantes': [
            {'jugador_id': 1, 'apodo': 'Capi', 'uid': '12***89', 'rol': 'captain', 'estado': 'accepted', 'estado_texto': 'Aceptó', 'datos_completos': true, 'soy_yo': true},
            {'jugador_id': 2, 'apodo': 'Sniper', 'uid': '98***21', 'rol': 'player', 'estado': 'invited', 'estado_texto': 'Invitado', 'datos_completos': false, 'soy_yo': false},
          ],
        },
        {'id': 3, 'nombre': 'Viejos', 'estado': 'registered', 'inscripcion': {'codigo': 'RF-AB12'}},
      ],
      'invitaciones': [
        {'id': 9, 'nombre': 'Rivales', 'estado': 'forming', 'capitan': 'Boss', 'aceptados': 3, 'lugares': 4},
      ],
    });

    expect(overview.myDataComplete, isFalse);
    expect(overview.myMissing, ['cédula']);
    expect(overview.forming?.name, 'Los Jaguares');
    expect(overview.forming?.members.first.isCaptain, isTrue);
    expect(overview.forming?.members.last.invited, isTrue);
    expect(overview.squads.last.registered, isTrue);
    expect(overview.squads.last.trackingCode, 'RF-AB12');
    expect(overview.invitations.single.captainName, 'Boss');

    final window = RegistrationWindowInfo.fromJson({
      'abiertas': true,
      'estado': 'open',
      'cantones': [
        {'id': 4, 'canton': 'Tena'},
      ],
    });
    expect(window.open, isTrue);
    expect(window.cantons.single.name, 'Tena');
  });

  test('lee lugares reservados, búsqueda en toda la base y escuadras anteriores', () {
    final squad = SquadInfo.fromJson({
      'id': 3,
      'nombre': 'Los Pumas',
      'estado': 'forming',
      'soy_capitan': true,
      'lugares': 4,
      'integrantes': [
        {'jugador_id': 1, 'apodo': 'Kaiser', 'rol': 'captain', 'estado': 'accepted'},
        {'jugador_id': 2, 'apodo': 'Puma', 'rol': 'starter', 'estado': 'invited'},
      ],
      'pendientes': [
        {'id': 9, 'apodo': 'SinApp', 'uid': '•••102', 'estado_texto': 'Aún no tiene la app'},
      ],
    });
    expect(squad.pending.single.nickname, 'SinApp');
    expect(squad.freeSlots, 1);

    final search = PlayerSearchResult.fromJson({
      'jugadores': [
        {'id': 2, 'apodo': 'Puma', 'uid': '•••101'},
      ],
      'sin_app': [
        {'ref': 44, 'apodo': 'Viejo', 'uid': '•••102', 'escuadra': 'Los Jaguares'},
      ],
    });
    expect(search.players.single.id, 2);
    expect(search.withoutApp.single.ref, 44);
    expect(search.withoutApp.single.squad, 'Los Jaguares');
    expect(const PlayerSearchResult().isEmpty, isTrue);

    final previous = PreviousSquad.fromJson({
      'id': 12,
      'nombre': 'Los Jaguares',
      'torneo': 'Napo 2026',
      'integrantes': [
        {'apodo': 'Kaiser', 'soy_yo': true, 'tiene_app': true},
        {'apodo': 'Viejo', 'soy_yo': false, 'tiene_app': false},
      ],
    });
    expect(previous.registrationId, 12);
    expect(previous.members.where((m) => !m.hasApp).single.nickname, 'Viejo');

    final result = InviteResult.fromJson({'escuadra': {'id': 3, 'nombre': 'Los Pumas'}, 'agregados': 2, 'avisos': ['X: ya invitado']});
    expect(result.added, 2);
    expect(result.warnings, ['X: ya invitado']);
  });
}
