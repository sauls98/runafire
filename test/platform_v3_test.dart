import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportflix/runa/platform_models.dart';
import 'package:sportflix/runa/runa_api.dart';

void main() {
  test('el tablero en vivo se lee completo', () async {
    late http.Request seen;
    final api = RunaApi(
      baseUrl: 'https://ejemplo.test/api/app/v1',
      client: MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'torneo': 'Runa Fire 2026',
            'fase': 'Fase cantonal',
            'partidas_jugadas': 12,
            'en_vivo': true,
            'partidas': [
              {'id': 4, 'nombre': 'Partida 5', 'sala': 'Sala Tena', 'estado': 'live', 'hora': '2026-11-28T20:00:00-05:00'},
            ],
            'tabla': [
              {'posicion': 1, 'escuadra': 'Jaguares', 'canton': 'Tena', 'puntos': 88, 'bajas': 40, 'booyahs': 2, 'partidas': 4, 'estado': 'qualified'},
            ],
            'jugadores': [
              {'apodo': 'Kaiser', 'escuadra': 'Jaguares', 'bajas': 21, 'partidas': 4, 'promedio': 5.3},
            ],
            'transmision': {'titulo': 'Final Tena', 'plataforma': 'youtube', 'url': 'https://youtu.be/x', 'estado': 'live'},
            'actualizado': '2026-11-28T20:05:00-05:00',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final board = await api.liveBoard();
    expect(seen.url.path, '/api/app/v1/en-vivo');
    expect(seen.headers['Authorization'], isNull);
    expect(board.empty, isFalse);
    expect(board.live, isTrue);
    expect(board.matches.single.live, isTrue);
    expect(board.table.single.team, 'Jaguares');
    expect(board.table.single.points, 88);
    expect(board.players.single.average, 5.3);
    expect(board.stream!.live, isTrue);
  });

  test('sin torneo el tablero queda vacío', () {
    expect(LiveBoard.fromJson({'torneo': null, 'tabla': []}).empty, isTrue);
  });

  test('grupo de chat con integrantes y mi id', () {
    final g = ChatGroup.fromJson({
      'id': 3,
      'nombre': 'Entreno',
      'mio': true,
      'creador_id': 7,
      'yo_id': 7,
      'miembros': [
        {'id': 7, 'apodo': 'Kaiser'},
        {'id': 9, 'apodo': 'Rey'},
      ],
    });
    expect(g.mine, isTrue);
    expect(g.meId, 7);
    expect(g.members.map((m) => m.id), [7, 9]);
  });

  test('XP trae logros por desbloquear y la temporada', () {
    final xp = XpInfo.fromJson({
      'xp': 300,
      'nivel': 2,
      'por_desbloquear': [
        {'icono': '🤝', 'nombre': 'Sociable', 'detalle': 'Ten 10 amigos', 'actual': 4, 'meta': 10},
      ],
      'temporada': {
        'nombre': 'Temporada Noviembre 2026',
        'termina': DateTime.now().add(const Duration(days: 3, hours: 2)).toIso8601String(),
        'puntos': 120,
        'desglose': [
          ['Publicaciones', 100],
          ['Bajas', 20],
        ],
      },
    });
    expect(xp.locked.single.progress, closeTo(0.4, 0.001));
    expect(xp.season!.points, 120);
    expect(xp.season!.daysLeft, 3);
    expect(xp.season!.breakdown.first, ('Publicaciones', 100));
  });

  test('mensaje directo con nota de voz', () {
    final m = DirectMessage.fromJson({'id': 1, 'texto': '', 'mio': true, 'audio': 'https://x/storage/chats/voz/a.m4a', 'audio_segundos': 9});
    expect(m.audio, isNotNull);
    expect(m.audioSeconds, 9);
    expect(m.text, isEmpty);
  });

  test('la nota de voz se sube como archivo «audio» con su duración', () async {
    late http.BaseRequest seen;
    final api = RunaApi(
      baseUrl: 'https://ejemplo.test/api/app/v1',
      client: MockClient.streaming((request, body) async {
        seen = request;
        final bytes = await body.toBytes();
        expect(utf8.decode(bytes, allowMalformed: true), contains('name="audio"; filename="nota.m4a"'));
        expect(utf8.decode(bytes, allowMalformed: true), contains('name="segundos"'));
        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode({'mensaje': {'id': 5, 'texto': '', 'mio': true, 'audio': 'https://x/a.m4a', 'audio_segundos': 4}}))),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final sent = await api.sendDirectVoice('rf_token', 9, utf8.encode('audio'), seconds: 4);
    expect(seen.url.path, '/api/app/v1/amigos/9/mensajes');
    expect(sent.audioSeconds, 4);
  });

  test('reportar un error nunca lanza aunque no haya conexión', () async {
    final api = RunaApi(baseUrl: 'https://ejemplo.test/api/app/v1', client: MockClient((_) async => throw Exception('sin red')));
    await api.reportError(message: 'Null check operator', version: '1.1.0', platform: 'android');
  });
}
