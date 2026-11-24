import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportflix/runa/content_repository.dart';
import 'package:sportflix/runa/favorites_store.dart';
import 'package:sportflix/runa/models.dart';

class _FakeBundle extends AssetBundle {
  _FakeBundle(this.payload);

  final String payload;

  @override
  Future<ByteData> load(String key) async => throw UnimplementedError();

  @override
  Future<String> loadString(String key, {bool cache = true}) async => payload;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('FavoritesStore', () {
    test('guarda y recupera favoritos de eventos y fotos', () async {
      final store = FavoritesStore();
      await store.load();
      expect(store.count, 0);

      expect(await store.toggleEvent('evento-1'), isTrue);
      expect(await store.togglePhoto('foto-1'), isTrue);
      expect(store.count, 2);
      expect(store.isEventFavorite('evento-1'), isTrue);
      expect(store.isPhotoFavorite('foto-1'), isTrue);

      final reloaded = FavoritesStore();
      await reloaded.load();
      expect(reloaded.isEventFavorite('evento-1'), isTrue);
      expect(reloaded.isPhotoFavorite('foto-1'), isTrue);

      expect(await reloaded.toggleEvent('evento-1'), isFalse);
      expect(reloaded.isEventFavorite('evento-1'), isFalse);
    });

    test('notifica a los listeners al cambiar', () async {
      final store = FavoritesStore();
      await store.load();
      var notifications = 0;
      store.addListener(() => notifications++);

      await store.toggleEvent('evento-1');
      expect(notifications, 1);
      await store.togglePhoto('foto-1');
      expect(notifications, 2);
    });
  });

  group('ContentRepository', () {
    test('carga el JSON incluido y lo deja en caché', () async {
      final cache = MemoryContentCache();
      final repository = ContentRepository(
        bundle: _FakeBundle(
          '{"eventos":[{"nombre":"Encuentro","fecha":"2026-12-01"}]}',
        ),
        cache: cache,
      );

      final snapshot = await repository.refresh();
      expect(snapshot.origin, ContentOrigin.bundled);
      expect(snapshot.content.events.single.name, 'Encuentro');

      final cached = await cache.read();
      expect(cached, isNotNull);
      expect(cached!.content.events.single.name, 'Encuentro');

      repository.dispose();
    });

    test('un JSON incluido inválido no rompe la carga', () async {
      final repository = ContentRepository(
        bundle: _FakeBundle('{ esto no es json'),
        cache: MemoryContentCache(),
      );

      final snapshot = await repository.refresh();
      expect(snapshot.content.isEmpty, isTrue);

      repository.dispose();
    });

    test('usa el contenido remoto válido y lo guarda', () async {
      final cache = MemoryContentCache();
      final repository = ContentRepository(
        remoteUrl: 'https://example.com/runa_fire.json',
        client: MockClient((request) async {
          expect(request.url.toString(), 'https://example.com/runa_fire.json');
          return http.Response(
            jsonEncode({
              'eventos': [
                {'nombre': 'Desde la nube', 'fecha': '2026-12-01'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
        bundle: _FakeBundle('{}'),
        cache: cache,
      );

      final snapshot = await repository.refresh();
      expect(snapshot.origin, ContentOrigin.remote);
      expect(snapshot.content.events.single.name, 'Desde la nube');
      expect((await cache.read())?.content.events.single.name, 'Desde la nube');

      repository.dispose();
    });

    test('si falla la red conserva el último contenido guardado', () async {
      final cache = MemoryContentCache();
      await cache.write(
        ContentSnapshot(
          content: Content.fromJson({
            'eventos': [
              {'nombre': 'Guardado', 'fecha': '2026-12-01'},
            ],
          }),
          origin: ContentOrigin.remote,
          fetchedAt: DateTime(2026, 1, 1),
          payload:
              '{"eventos":[{"nombre":"Guardado","fecha":"2026-12-01"}]}',
        ),
      );

      final repository = ContentRepository(
        remoteUrl: 'https://example.com/runa_fire.json',
        client: MockClient((_) async => http.Response('sin servicio', 503)),
        bundle: _FakeBundle(
          '{"eventos":[{"nombre":"Incluido","fecha":"2026-01-01"}]}',
        ),
        cache: cache,
      );

      final snapshot = await repository.refresh();
      expect(snapshot.origin, ContentOrigin.cache);
      expect(snapshot.content.events.single.name, 'Guardado');

      repository.dispose();
    });

    test('sin caché ni red usa el JSON incluido', () async {
      final repository = ContentRepository(
        remoteUrl: 'https://example.com/runa_fire.json',
        client: MockClient((_) async => http.Response('', 500)),
        bundle: _FakeBundle(
          '{"eventos":[{"nombre":"Incluido","fecha":"2026-01-01"}]}',
        ),
        cache: MemoryContentCache(),
      );

      final snapshot = await repository.refresh();
      expect(snapshot.origin, ContentOrigin.bundled);
      expect(snapshot.content.events.single.name, 'Incluido');

      repository.dispose();
    });
  });
}
