import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/dates.dart';
import 'package:sportflix/runa/models.dart';
import 'package:sportflix/runa/reminders.dart';

void main() {
  group('parseLooseDate', () {
    test('entiende formatos habituales', () {
      expect(parseLooseDate('2026-12-12'), DateTime(2026, 12, 12));
      expect(parseLooseDate('12/12/2026'), DateTime(2026, 12, 12));
      expect(parseLooseDate('12-12-2026'), DateTime(2026, 12, 12));
      expect(parseLooseDate('12 de diciembre de 2026'), DateTime(2026, 12, 12));
      expect(parseLooseDate('diciembre 12, 2026'), DateTime(2026, 12, 12));
      expect(parseLooseDate('12 dic 2026'), DateTime(2026, 12, 12));
      expect(parseLooseDate('2026-12-12T15:00:00'), DateTime(2026, 12, 12));
    });

    test('rechaza fechas imposibles o vacías', () {
      expect(parseLooseDate(''), isNull);
      expect(parseLooseDate('por confirmar'), isNull);
      expect(parseLooseDate('31/02/2026'), isNull);
      expect(parseLooseDate('2026-13-01'), isNull);
    });
  });

  group('parseLooseTime', () {
    test('normaliza horas', () {
      expect(formatTimeLabel('15:00'), '15:00');
      expect(formatTimeLabel('15.30'), '15:30');
      expect(formatTimeLabel('3:00 pm'), '15:00');
      expect(formatTimeLabel('9 a.m.'), '09:00');
      expect(formatTimeLabel('12:00 am'), '00:00');
      expect(formatTimeLabel('sin hora'), 'sin hora');
    });
  });

  group('Content', () {
    test('tolera campos faltantes y entradas inválidas', () {
      final content = Content.fromJson({
        'eventos': [
          {'nombre': 'Evento válido', 'fecha': '2026-12-01'},
          {'lugar': 'Sin nombre'},
          'Evento como texto',
          42,
        ],
        'albumes': [
          {'nombre': 'Álbum', 'fotos': [
            {'archivo': 'assaets/a.png'},
            {'descripcion': 'sin archivo'},
            'assaets/b.png',
          ]},
          {'fotos': []},
        ],
      });

      expect(content.events, hasLength(2));
      expect(content.events.first.name, 'Evento válido');
      expect(content.events.last.name, 'Evento como texto');
      expect(content.albums, hasLength(2));
      expect(content.albums.first.photos, hasLength(2));
      expect(content.photoCount, 2);
    });

    test('no falla con JSON inesperado', () {
      expect(Content.fromJson(null).isEmpty, isTrue);
      expect(Content.fromJson('texto').isEmpty, isTrue);
      expect(Content.decode('{no es json'), isNull);
      expect(Content.fromPayloadOrEmpty('{}').isEmpty, isTrue);
    });

    test('ordena, separa próximos/pasados y detecta el siguiente', () {
      final payload = jsonEncode({
        'eventos': [
          {'nombre': 'Pasado', 'fecha': '2020-01-01'},
          {'nombre': 'Después', 'fecha': '2999-02-01'},
          {'nombre': 'Antes', 'fecha': '2999-01-01'},
          {'nombre': 'Sin fecha'},
        ],
      });

      final content = Content.decode(payload)!;
      expect(content.events.first.name, 'Pasado');
      expect(content.past, hasLength(1));
      expect(content.upcoming.map((e) => e.name).take(2), ['Antes', 'Después']);
      expect(content.nextEvent?.name, 'Antes');
    });

    test('genera identificadores únicos para duplicados', () {
      final content = Content.fromJson({
        'eventos': [
          {'nombre': 'Igual', 'fecha': '2026-01-01'},
          {'nombre': 'Igual', 'fecha': '2026-01-01'},
        ],
      });
      expect(content.events.map((e) => e.id).toSet(), hasLength(2));
    });
  });

  group('countdownLabel', () {
    test('describe días, horas y eventos pasados', () {
      final now = DateTime(2026, 12, 1, 10);
      expect(
        countdownLabel(DateTime(2026, 12, 4, 10), now: now),
        'Faltan 3 días',
      );
      expect(
        countdownLabel(DateTime(2026, 12, 2, 9), now: now),
        'Faltan 23 horas',
      );
      expect(
        countdownLabel(DateTime(2026, 12, 2, 9, 30), now: now),
        'Faltan 23 h 30 min',
      );
      expect(
        countdownLabel(DateTime(2026, 11, 30, 10), now: now),
        'Ya comenzó',
      );
    });
  });

  group('recordatorios', () {
    test('programa el aviso la mañana anterior', () {
      final event = EventItem(
        id: 'evento',
        name: 'Encuentro',
        place: 'Lima',
        rawDate: '2026-12-12',
        date: DateTime(2026, 12, 12),
        hour: 15,
        minute: 0,
      );
      expect(
        reminderTimeFor(event, now: DateTime(2026, 12, 1)),
        DateTime(2026, 12, 11, 9),
      );
      expect(
        reminderTimeFor(event, now: DateTime(2026, 12, 12, 10)),
        DateTime(2026, 12, 12, 14),
      );
      expect(
        reminderTimeFor(event, now: DateTime(2026, 12, 13)),
        isNull,
      );
    });

    test('el id de notificación es estable y positivo', () {
      final first = stableNotificationId('evento-uno');
      expect(first, stableNotificationId('evento-uno'));
      expect(first, isNot(stableNotificationId('evento-dos')));
      expect(first, greaterThan(0));
    });
  });
}
