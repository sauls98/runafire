import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/models.dart';

void main() {
  Map<String, Object?> event(Map<String, Object?> extra) => {
        'id': 'orellana',
        'nombre': 'Runa Fire Orellana',
        'fecha': '2026-01-01',
        'lugar': 'Orellana',
        ...extra,
      };

  test('inscripciones abiertas: cuenta hasta el cierre', () {
    final closes = DateTime.now().add(const Duration(days: 3));
    final e = EventItem.tryParse(event({'inscripciones': 'abiertas', 'cierre_inscripcion': closes.toIso8601String().substring(0, 10), 'inscripciones_hasta': closes.toUtc().toIso8601String()}), <String>{})!;
    expect(e.registrationOpen, isTrue);
    expect(e.countdown?.$1, 'Inscripciones cierran en');
  });

  test('inscripciones programadas: cuenta hasta la apertura', () {
    final opens = DateTime.now().add(const Duration(days: 2));
    final e = EventItem.tryParse(event({'inscripciones': 'proximamente', 'inscripciones_desde': opens.toUtc().toIso8601String()}), <String>{})!;
    expect(e.countdown?.$1, 'Inscripciones abren en');
  });

  test('inscripciones cerradas: cuenta hasta el arranque del torneo', () {
    final kickoff = DateTime.now().add(const Duration(days: 5));
    final e = EventItem.tryParse(event({'inscripciones': 'cerradas', 'arranque': kickoff.toUtc().toIso8601String()}), <String>{})!;
    expect(e.countdown?.$1, 'El torneo arranca en');
  });
}
