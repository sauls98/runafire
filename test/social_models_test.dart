import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/social_models.dart';

void main() {
  test('lee amigos, perfil con estadísticas, actividad y reacciones de la API', () {
    final overview = FriendsOverview.fromJson({
      'amigos': [
        {'id': 2, 'apodo': 'Puma', 'escuadra': 'Los Pumas', 'no_leidos': 3, 'solicitud_id': 9},
      ],
      'recibidas': [
        {'id': 5, 'apodo': 'Kaiser', 'solicitud_id': 11},
      ],
      'enviadas': [],
    });
    expect(overview.friends.single.unread, 3);
    expect(overview.friends.single.squad, 'Los Pumas');
    expect(overview.received.single.requestId, 11);

    final profile = PublicPlayerProfile.fromJson({
      'id': 2,
      'apodo': 'Puma',
      'relacion': 'amigo',
      'amigos': 4,
      'escuadras': [
        {'nombre': 'Los Pumas', 'torneo': 'Orellana 2027', 'rol': 'Capitán', 'estado': 'Aprobada'},
      ],
      'estadisticas': {'partidas': 6, 'bajas': 21, 'promedio_bajas': 3.5},
    });
    expect(profile.relation, 'amigo');
    expect(profile.squads.single.role, 'Capitán');
    expect(profile.stats['promedio_bajas'], 3.5);

    final activity = ActivitySummary.fromJson({
      'no_leidas': 2,
      'mensajes_sin_leer': 1,
      'solicitudes': 1,
      'notificaciones': [
        {'id': 1, 'tipo': 'friend_request', 'titulo': 'Kaiser quiere ser tu amigo', 'datos': {'jugador_id': 5}},
      ],
    });
    expect(activity.friendsBadge, 2);
    expect(activity.items.single.playerId, 5);

    final reactions = PhotoReactions.fromJson({
      'total': 5,
      'por_tipo': {'love': 3, 'haha': 2},
      'mia': 'love',
    });
    expect(reactions.mine, 'love');
    expect(reactions.top, ['❤️', '😂']);
    expect(PhotoReactions.fromJson({'total': 0, 'mia': null}).mine, isNull);
  });

  test('lee y arma el perfil social (gustos, qué busca, perfil gamer, en común)', () {
    final mine = MySocialProfile.fromJson({
      'jugador': {'id': 7, 'apodo': 'Kaiser'},
      'perfil': {'bio': 'Rusher de Coca', 'busco': ['escuadra'], 'gustos': ['Anime'], 'rol': 'Rusher', 'rango': 'Heroico', 'horario': 'Noche', 'visible_en_descubrir': false},
      'fotos': [
        {'id': 1, 'url': 'https://x/a.webp', 'miniatura': 'https://x/a-mini.webp', 'reacciones': {'total': 2, 'por_tipo': {'love': 2}, 'mia': null}},
      ],
      'opciones': {
        'busco': [
          {'clave': 'escuadra', 'texto': 'Escuadra'},
        ],
        'gustos': [
          {'grupo': 'Más', 'opciones': ['Anime', 'Fútbol']},
        ],
        'roles': ['Rusher'],
        'rangos': ['Heroico'],
        'modos': [],
        'horarios': ['Noche'],
      },
    });
    expect(mine.myId, 7);
    expect(mine.profile.discoverable, isFalse);
    expect(mine.profile.gamerTags, ['🎯 Rusher', '🏅 Heroico', '🕒 Noche']);
    expect(mine.photos.single.reactions.total, 2);
    expect(mine.options.interestGroups.single.$2, ['Anime', 'Fútbol']);
    expect(mine.profile.toJson()['busco'], ['escuadra']);

    final card = DiscoverCard.fromJson({'id': 3, 'apodo': 'Puma', 'perfil': {'bio': 'Hola'}, 'en_comun': ['Anime', 'Juegan en la noche']});
    expect(card.profile.bio, 'Hola');
    expect(card.inCommon, hasLength(2));
    expect(const SocialProfile().isEmpty, isTrue);
  });
}
