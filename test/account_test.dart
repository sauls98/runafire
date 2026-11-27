import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportflix/runa/account_store.dart';
import 'package:sportflix/runa/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Contenido incluido', () {
    test('as/runa_fire.json trae todas las secciones', () async {
      final payload = await rootBundle.loadString('as/runa_fire.json');
      final content = Content.decode(payload)!;
      expect(content.events, isNotEmpty);
      expect(content.news, isNotEmpty);
      expect(content.results, isNotEmpty);
      expect(content.notices, isNotEmpty);
      expect(content.faqs, isNotEmpty);
      expect(content.brand.origin, contains('Amazonía'));
      final demo = content.demoRegistration!;
      expect(demo.stage, RegistrationStage.credentials);
      expect(demo.credentials.where((c) => c.published), hasLength(1));
      expect(demo.members.firstWhere((m) => m.role == 'Capitán').schedule, isNotEmpty);
      // Los resultados quedan ordenados por puntos.
      expect(content.results.first.champion!.position, 1);
    });

    test('las imágenes referenciadas existen como assets', () async {
      final payload = await rootBundle.loadString('as/runa_fire.json');
      final paths = RegExp(r'"(assaets/[^"]+)"').allMatches(payload).map((m) => m.group(1)!).toSet();
      expect(paths, isNotEmpty);
      for (final path in paths) {
        final data = await rootBundle.load(path);
        expect(data.lengthInBytes, greaterThan(0), reason: path);
      }
    });
  });

  group('Modelos nuevos', () {
    test('evento con inscripción abierta calcula cupos', () {
      final content = Content.fromJson({
        'eventos': [
          {
            'nombre': 'Copa',
            'fecha': '2099-01-10',
            'inscripciones': 'abiertas',
            'cupos': 40,
            'inscritos': 30,
          },
        ],
      });
      final event = content.events.single;
      expect(event.registrationOpen, isTrue);
      expect(event.slotsLeft, 10);
      expect(event.occupancy, closeTo(0.75, 0.001));
      expect(content.openForRegistration, hasLength(1));
    });

    test('una sala sin ID no se considera publicada', () {
      final credential = MatchCredential.tryParse({'partida': 'P1', 'publicada': true})!;
      expect(credential.published, isFalse);
    });

    test('la inscripción se serializa y se vuelve a leer igual', () {
      const original = Registration(
        code: 'RF-1',
        team: 'Equipo',
        eventName: 'Copa',
        stage: RegistrationStage.validating,
        members: [Member(name: 'Uno', uid: '123456', role: 'Capitán', verified: false)],
        local: true,
      );
      final copy = Registration.tryParse(jsonDecode(jsonEncode(original.toJson())))!;
      expect(copy.stage, RegistrationStage.validating);
      expect(copy.local, isTrue);
      expect(copy.members.single.uid, '123456');
    });
  });

  group('AccountStore', () {
    test('sesión, inscripción local, avisos y chat persisten', () async {
      final store = AccountStore();
      await store.load();
      expect(store.signedIn, isFalse);

      await store.signInWithGoogle(email: 'Capitan@Gmail.com', name: 'Jaguares', apiToken: 'tok-1');
      final saved = await store.submitRegistration(const Registration(
        code: '',
        team: 'Nueva escuadra',
        eventName: 'Copa',
        stage: RegistrationStage.submitted,
        members: [],
      ));
      expect(saved.code, startsWith('RF-'));
      await store.markNoticesRead(['aviso-1']);
      await store.sendSupportMessage('Hola');

      final reloaded = AccountStore();
      await reloaded.load();
      expect(reloaded.session?.code, 'capitan@gmail.com');
      expect(reloaded.session?.connected, isTrue);
      expect(reloaded.localRegistrations.single.team, 'Nueva escuadra');
      expect(reloaded.isNoticeRead('aviso-1'), isTrue);
      expect(reloaded.chat.single.fromUser, isTrue);

      await reloaded.signOut();
      final afterSignOut = AccountStore();
      await afterSignOut.load();
      expect(afterSignOut.signedIn, isFalse);
      expect(afterSignOut.localRegistrations, hasLength(1));
    });

    test('las sesiones sin validar en el servidor se descartan al abrir', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        AccountStore.sessionKey: jsonEncode({'codigo': 'RF-DEMO', 'nombre': 'Demo', 'demo': true}),
      });
      final store = AccountStore();
      await store.load();
      expect(store.signedIn, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AccountStore.sessionKey), isNull);
    });

    test('el ID de Free Fire queda vinculado a la cuenta de Gmail', () async {
      final store = AccountStore();
      await store.load();
      await store.signInWithGoogle(email: 'Jugador@Gmail.com', name: 'Jugador Uno', apiToken: 'tok');
      expect(store.profile, isNull);
      await store.saveProfile(const PlayerProfile(gameId: '512 884 103', nickname: 'Uno', canton: 'Tena'));
      expect(store.profile?.gameId, '512884103');
      expect(store.profile?.formattedId, '512 884 103');
      expect(store.profile?.linkedAt, isNotNull);

      // Al cerrar sesión y volver con el mismo correo el ID sigue ahí.
      await store.signOut();
      expect(store.profile, isNull);
      final reloaded = AccountStore();
      await reloaded.load();
      await reloaded.signInWithGoogle(email: 'jugador@gmail.com', name: 'Jugador Uno', apiToken: 'tok');
      expect(reloaded.profile?.nickname, 'Uno');

      // Otra cuenta no lo ve.
      await reloaded.signInWithGoogle(email: 'otra@gmail.com', name: 'Otra', apiToken: 'tok');
      expect(reloaded.profile, isNull);

      await reloaded.signInWithGoogle(email: 'jugador@gmail.com', name: 'Jugador Uno', apiToken: 'tok');
      await reloaded.clearLocalData();
      expect(reloaded.signedIn, isFalse);
      await reloaded.signInWithGoogle(email: 'jugador@gmail.com', name: 'Jugador Uno', apiToken: 'tok');
      expect(reloaded.profile, isNull);
    });
  });
}
