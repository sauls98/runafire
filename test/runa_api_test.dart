import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportflix/runa/content_repository.dart';
import 'package:sportflix/runa/models.dart';
import 'package:sportflix/runa/runa_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('la API envía la clave de la app y el token del jugador', () async {
    late http.Request seen;
    final api = RunaApi(
      baseUrl: 'https://ejemplo.test/api/app/v1/',
      appKey: 'clave',
      client: MockClient((request) async {
        seen = request;
        return http.Response(jsonEncode({'jugador': {'id': 1}, 'inscripciones': []}), 200);
      }),
    );

    await api.me('rf_token');
    expect(seen.url.toString(), 'https://ejemplo.test/api/app/v1/yo');
    expect(seen.headers['X-Runa-App-Key'], 'clave');
    expect(seen.headers['Authorization'], 'Bearer rf_token');
  });

  test('los errores de la API llegan con su mensaje y código', () async {
    final api = RunaApi(
      baseUrl: 'https://ejemplo.test/api/app/v1',
      client: MockClient((_) async => http.Response(
            jsonEncode({'message': 'No encontramos una escuadra donde seas capitán.', 'code': 'NOT_CAPTAIN'}),
            404,
            headers: {'content-type': 'application/json; charset=utf-8'},
          )),
    );

    expect(
      () => api.linkCaptain('rf_x', gameId: '123456', cedula: '1500000001'),
      throwsA(isA<RunaApiException>()
          .having((e) => e.code, 'code', 'NOT_CAPTAIN')
          .having((e) => e.message, 'message', contains('capitán'))),
    );
  });

  test('una inscripción aprobada con partida se muestra con salas y cronograma', () {
    final registration = RunaApi.registrationFrom({
      'codigo': 'ABCDE12345',
      'escuadra': 'Los Halcones',
      'evento': 'Copa Napo',
      'canton': 'Tena',
      'estado': 'approved',
      'enviada': '2026-11-01T10:00:00-05:00',
      'integrantes': [
        {'apodo': 'HalconLider', 'rol': 'captain', 'rol_texto': 'Capitán', 'uid': '•••••••890', 'datos_completos': true},
      ],
      'proxima_partida': {'room': 'SALA 07', 'date': '2026-12-06', 'start': '14:00', 'slot': 3, 'phase': 'Fase 1'},
    });

    expect(registration.stage, RegistrationStage.credentials);
    expect(registration.members.single.name, 'HalconLider');
    expect(registration.schedule.single.room, 'SALA 07');
    final again = Registration.tryParse(jsonDecode(jsonEncode(registration.toJson())));
    expect(again?.schedule.single.room, 'SALA 07');
  });

  test('el contenido usa el ETag: con 304 se reutiliza la caché', () async {
    var calls = 0;
    String? ifNoneMatch;
    final payload = await rootBundle.loadString(ContentRepository.assetPath);
    final repository = ContentRepository(
      remoteUrl: 'https://ejemplo.test/api/app/v1/contenido',
      appKey: 'clave',
      cache: MemoryContentCache(),
      client: MockClient((request) async {
        calls++;
        ifNoneMatch = request.headers['If-None-Match'];
        return calls == 1
            ? http.Response.bytes(utf8.encode(payload), 200, headers: {'etag': '"v1"'})
            : http.Response('', 304);
      }),
    );

    final first = await repository.refresh();
    expect(first.origin, ContentOrigin.remote);
    final second = await repository.refresh();
    expect(ifNoneMatch, '"v1"');
    expect(second.origin, ContentOrigin.remote);
    expect(second.content.events.length, first.content.events.length);
  });

  test('las fotos de la API traen miniatura y las del JSON usan la imagen completa', () {
    final album = Album.tryParse({
      'nombre': 'Tena',
      'fotos': [
        {'archivo': 'https://ejemplo.test/storage/galeria/a.webp', 'miniatura': 'https://ejemplo.test/storage/galeria/a-mini.webp'},
        {'archivo': 'assaets/runa/rf-emblem-512.png'},
      ],
    }, <String>{});

    expect(album!.photos.first.thumb, endsWith('a-mini.webp'));
    expect(album.photos.last.thumb, 'assaets/runa/rf-emblem-512.png');
  });

  test('una inscripción de pago queda en la etapa «Pago» hasta verificarlo y se guarda con su historial', () {
    Map<String, Object?> raw(String paymentStatus) => {
          'codigo': 'ABCDE12345',
          'escuadra': 'Los Jaguares',
          'estado': 'pending',
          'integrantes': [
            {'apodo': 'Kaiser', 'rol': 'captain', 'datos_completos': true, 'foto': true},
          ],
          'pago': {
            'estado': paymentStatus,
            'estado_texto': 'Comprobante rechazado',
            'monto': '10.00',
            'instrucciones': 'Banco Pichincha 2200000000',
            'puede_subir': paymentStatus != 'verified',
            'historial': [
              {'estado': 'rejected', 'estado_texto': 'Rechazado', 'nota': 'No se lee', 'enviado': '2026-11-25T10:00:00Z'},
            ],
          },
        };

    final pending = RunaApi.registrationFrom(raw('rejected'));
    expect(pending.stage, RegistrationStage.payment);
    expect(pending.stages, contains(RegistrationStage.payment));
    expect(pending.payment!.rejected, isTrue);
    expect(pending.payment!.rejectionNote, 'No se lee');
    expect(pending.members.single.hasPhoto, isTrue);

    final verified = RunaApi.registrationFrom(raw('verified'));
    expect(verified.stage, RegistrationStage.validating);
    expect(verified.history.map((h) => h.stage), contains(RegistrationStage.payment));

    // Persistida en el teléfono conserva el pago.
    final restored = Registration.tryParse(jsonDecode(jsonEncode(pending.toJson())))!;
    expect(restored.payment!.amount, '10.00');
    expect(restored.payment!.history.single.note, 'No se lee');

    // Edición gratuita: sin etapa de pago.
    final free = RunaApi.registrationFrom({'codigo': 'X', 'escuadra': 'Libres', 'estado': 'pending', 'integrantes': const []});
    expect(free.payment, isNull);
    expect(free.stages, isNot(contains(RegistrationStage.payment)));
    expect(free.stage, RegistrationStage.validating);
  });
}
