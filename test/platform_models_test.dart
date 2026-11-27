import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/platform_models.dart';

void main() {
  test('sala con claves autorizadas y sala pendiente', () {
    final rooms = RoomInfo.listFrom([
      {'escuadra': 'Jaguares', 'estado': 'lista', 'mensaje': 'No compartas', 'sala': 'Sala 2', 'claves': {'tipo': 'id', 'id_sala': '1234567', 'contrasena': '9988'}},
      {'escuadra': 'Pumas', 'estado': 'pendiente', 'mensaje': 'Pronto'},
    ]);
    expect(rooms.first.ready, isTrue);
    expect(rooms.first.roomId, '1234567');
    expect(rooms.first.password, '9988');
    expect(rooms.last.ready, isFalse);
    expect(rooms.last.password, isNull);
  });

  test('RUNA XP calcula el progreso al siguiente nivel', () {
    final xp = XpInfo.fromJson({
      'xp': 150, 'nivel': 2, 'titulo': 'Novato', 'actual_desde': 100, 'siguiente': 400,
      'desglose': [['Perfil gamer completo', 100], ['ID de Free Fire vinculado', 50]],
      'insignias': [{'icono': '🎮', 'nombre': 'Perfil gamer', 'detalle': 'x'}],
    });
    expect(xp.progress, closeTo(50 / 300, 0.001));
    expect(xp.breakdown.first.$2, 100);
    expect(xp.badges.single.name, 'Perfil gamer');
  });

  test('publicación, historia y chat de escuadra', () {
    final post = Post.fromJson({'id': 7, 'jugador': {'id': 3, 'apodo': 'Kaiser', 'verificado': true}, 'texto': 'GG', 'total_me_gusta': 4, 'me_gusta': true, 'mia': false});
    expect(post.author.nickname, 'Kaiser');
    expect(post.myReaction, 'fuego');
    expect(post.copyWith(clearReaction: true, likes: 3).liked, isFalse);
    final clip = Post.fromJson({'id': 8, 'jugador': {'id': 3, 'apodo': 'Kaiser'}, 'tipo': 'video', 'video': 'https://x/c.mp4', 'video_estado': 'ready', 'duracion': 42, 'mi_reaccion': 'rey', 'reacciones': {'rey': 2, 'fuego': 5}, 'reto': {'id': 4, 'titulo': 'Mejor booyah'}});
    expect(clip.isVideo, isTrue);
    expect(clip.reactions['fuego'], 5);
    expect(clip.challengeTitle, 'Mejor booyah');
    expect(reactionEmoji(clip.myReaction), '👑');
    final story = StoryGroup.fromJson({'jugador': {'id': 3, 'apodo': 'Kaiser'}, 'es_mia': true, 'items': [{'id': 9, 'foto': 'https://x/y.jpg', 'texto': 'Hola', 'vistas': 3, 'musica': {'id': 1, 'titulo': 'Selva', 'url': 'https://x/s.mp3', 'inicio': 30}}]});
    expect(story.items.single.photo, 'https://x/y.jpg');
    expect(story.items.single.views, 3);
    expect(story.items.single.music?.start, 30);
    final inbox = ChatInbox.fromJson({'chats': [{'tipo': 'amigo', 'id': 3, 'titulo': 'Kaiser', 'ultimo': 'Hola', 'no_leidos': 2, 'pendiente': true, 'jugador': {'id': 3, 'apodo': 'Kaiser'}}], 'solicitudes': [{'id': 5, 'jugador': {'id': 4, 'apodo': 'Puma'}, 'mensaje': '¿Jugamos?'}]});
    expect(inbox.threads.single.unread, 2);
    expect(inbox.threads.single.pending, isTrue);
    expect(inbox.requests.single.message, '¿Jugamos?');
    final msg = SquadChatMessage.fromJson({'id': 1, 'texto': 'A las 8', 'mio': true, 'jugador': {'apodo': 'Puma'}});
    expect(msg.mine, isTrue);
    expect(msg.nickname, 'Puma');
  });
}
