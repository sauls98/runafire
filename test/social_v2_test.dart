import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportflix/runa/account_store.dart';
import 'package:sportflix/runa/platform_models.dart';
import 'package:sportflix/runa/social_models.dart';
import 'package:sportflix/runa/token_vault.dart';
import 'package:sportflix/runa/ui/friends_page.dart' show chatPollDelay;
import 'package:sportflix/runa/ui/social_plus.dart' show mentionHandle;

/// Llavero en memoria para las pruebas.
class _MemoryVault implements TokenVault {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

Map<String, Object?> _post({Object? poll, bool saved = false, String text = ''}) => {
      'id': 7,
      'jugador': {'id': 1, 'apodo': 'Rey Jaguar'},
      'tipo': 'photo',
      'texto': text,
      'guardada': saved,
      'encuesta': poll,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('publicación con encuesta, guardada y #etiquetas', () {
    final post = Post.fromJson(_post(
      saved: true,
      text: '¿Quién gana? #Booyah #final #booyah correo@test.com',
      poll: {
        'opciones': [
          {'texto': 'Jaguares', 'votos': 3},
          {'texto': 'Pumas', 'votos': 1},
        ],
        'total': 4,
        'mi_voto': 0,
      },
    ));
    expect(post.saved, isTrue);
    expect(post.poll!.options, ['Jaguares', 'Pumas']);
    expect(post.poll!.share(0), 0.75);
    expect(post.poll!.voted, isTrue);
    expect(post.hashtags, ['booyah', 'final']);
    expect(Post.fromJson(_post()).poll, isNull);
  });

  test('cambiar el voto de la encuesta mueve un voto', () {
    const poll = PostPoll(options: ['A', 'B'], votes: [3, 1], myVote: 0);
    final moved = poll.withVote(1);
    expect(moved.votes, [2, 2]);
    expect(moved.myVote, 1);
    expect(moved.total, 4);
    const fresh = PostPoll(options: ['A', 'B'], votes: [0, 0]);
    expect(fresh.withVote(0).votes, [1, 0]);
    expect(fresh.share(0), 0);
  });

  test('comentarios en hilos: cada respuesta va bajo su comentario', () {
    final list = [
      for (final raw in [
        {'id': 1, 'jugador': {'id': 1, 'apodo': 'A'}, 'texto': 'uno'},
        {'id': 2, 'jugador': {'id': 2, 'apodo': 'B'}, 'texto': 'dos'},
        {'id': 3, 'jugador': {'id': 3, 'apodo': 'C'}, 'texto': 'resp a uno', 'responde_a': 1, 'me_gusta': true, 'total_me_gusta': 2},
      ])
        PostComment.fromJson(raw),
    ];
    expect(threadComments(list).map((c) => c.id), [1, 3, 2]);
    expect(list.last.liked, isTrue);
    expect(list.last.likes, 2);
    expect(list.last.copyWith(liked: false, likes: 1).likes, 1);
  });

  test('tendencias y mensajes con foto', () {
    final t = Trending.fromJson({
      'etiquetas': [
        {'etiqueta': 'booyah', 'total': 5},
      ],
      'publicaciones': [_post()],
    });
    expect(t.tags.single, ('booyah', 5));
    expect(t.posts.single.id, 7);

    final m = DirectMessage.fromJson({'id': 1, 'texto': '', 'mio': true, 'fecha': '2026-11-27T10:00:00Z', 'foto': 'https://x.test/a.jpg'});
    expect(m.photo, 'https://x.test/a.jpg');
    expect(DirectMessage.fromJson({'id': 2, 'texto': 'hola', 'foto': null}).photo, isNull);
  });

  test('menciones y espera del chat', () {
    expect(mentionHandle(' Rey  Jaguar '), '@Rey_Jaguar');
    expect(chatPollDelay(0), const Duration(seconds: 2));
    expect(chatPollDelay(6), const Duration(seconds: 4));
    expect(chatPollDelay(30), const Duration(seconds: 10));
  });

  group('sesión', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test('el token va al llavero cifrado, no a SharedPreferences', () async {
      final vault = _MemoryVault();
      final store = AccountStore(vault: vault);
      await store.load();
      await store.signInWithGoogle(email: 'a@gmail.com', name: 'Gmail Name', apiToken: 'secreto-1');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AccountStore.sessionKey), isNot(contains('secreto-1')));
      expect(vault.token, 'secreto-1');

      final reloaded = AccountStore(vault: vault);
      await reloaded.load();
      expect(reloaded.session?.apiToken, 'secreto-1');

      await reloaded.signOut();
      expect(vault.token, isNull);
    });

    test('una sesión antigua con token en texto plano se migra al llavero', () async {
      final vault = _MemoryVault();
      final store = AccountStore(vault: vault);
      await store.load();
      await store.signInWithGoogle(email: 'b@gmail.com', name: 'B', apiToken: 'viejo');
      // Simula la versión anterior: token dentro de la sesión y llavero vacío.
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonDecode(prefs.getString(AccountStore.sessionKey)!) as Map<String, Object?>;
      await prefs.setString(AccountStore.sessionKey, jsonEncode({...raw, 'token': 'viejo'}));
      vault.token = null;

      final reloaded = AccountStore(vault: vault);
      await reloaded.load();
      expect(reloaded.session?.apiToken, 'viejo');
      expect(vault.token, 'viejo');
      expect(prefs.getString(AccountStore.sessionKey), isNot(contains('viejo')));
    });

    test('el nombre de Gmail se puede cambiar y se conserva al volver a ingresar', () async {
      final vault = _MemoryVault();
      final store = AccountStore(vault: vault);
      await store.load();
      await store.signInWithGoogle(email: 'c@gmail.com', name: 'Nombre Gmail', apiToken: 't');
      await store.renameDisplay('  El   Jaguar ');
      expect(store.session?.displayName, 'El Jaguar');
      expect(store.hasCustomName, isTrue);

      await store.signOut();
      await store.signInWithGoogle(email: 'C@gmail.com', name: 'Nombre Gmail', apiToken: 't2');
      expect(store.session?.displayName, 'El Jaguar');
    });
  });
}
