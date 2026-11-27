import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/runa/app_version.dart';
import 'package:sportflix/runa/models.dart';
import 'package:sportflix/runa/social_models.dart';

void main() {
  test('compara versiones para exigir la actualización', () {
    expect(isOlderVersion('1.0.5', '1.0.6'), isTrue);
    expect(isOlderVersion('1.0.6', '1.0.6'), isFalse);
    expect(isOlderVersion('1.1.0', '1.0.9'), isFalse);
    expect(isOlderVersion('1.0.6', ''), isFalse);
  });

  test('limpia los rellenos invisibles de los apodos de Free Fire', () {
    expect(cleanDisplayText('ㅤƤR!Mㅤㅤx7'), 'ƤR!M x7');
    expect(cleanDisplayText('  ONLY   CAOS '), 'ONLY CAOS');
  });

  test('preferencias y tarjeta de RUNA MATCH', () {
    final prefs = DiscoverPrefs.fromJson({'distancia_km': 15, 'rango_min': 'Diamante', 'busco': ['escuadra'], 'solo_con_fotos': true});
    expect(prefs.activeCount, 4);
    expect(prefs.toJson()['distancia_km'], 15);
    final card = DiscoverCard.fromJson({
      'id': 3,
      'apodo': 'Puma',
      'verificado': true,
      'compatibilidad': 87,
      'motivos': ['📍 A menos de 5 km', '🎯 Sniper complementa tu rol'],
      'distancia': 'A menos de 5 km',
      'perfil': {'busca_escuadra_ya': true, 'estado': 'Booyah o nada', 'arma': 'AWM'},
    });
    expect(card.compatibility, 87);
    expect(card.card.verified, isTrue);
    expect(card.profile.lookingNow, isTrue);
    expect(card.profile.gamerTags, contains('🔫 AWM'));
  });
}
