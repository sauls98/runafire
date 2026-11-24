import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportflix/main.dart';
import 'package:sportflix/runa/app_state.dart';
import 'package:sportflix/runa/models.dart';
import 'package:sportflix/runa/theme.dart';
import 'package:sportflix/runa/ui/album_page.dart';
import 'package:sportflix/runa/ui/photo_viewer_page.dart';

Future<void> _waitFor(WidgetTester tester, Finder finder, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    // Deja avanzar la E/S real (assets, preferencias) además del reloj falso.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('portada → explorar → navega por todas las pestañas', (tester) async {
    _phone(tester);
    await tester.pumpWidget(const RunaFire());
    await _waitFor(tester, find.text('INGRESAR'));

    // Portada de bienvenida.
    expect(find.text('INGRESAR'), findsOneWidget);
    expect(find.text('Nacido orgullosamente en la Amazonía'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));

    await tester.ensureVisible(find.byKey(const ValueKey('welcome-guest')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('welcome-guest')));
    await _waitFor(tester, find.text('Inicio'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Inicio'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final label in ['Eventos', 'Inscripción', 'Resultados', 'Noticias']) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'pestaña $label');
    }

    // Resultados muestra el campeón del JSON incluido.
    await tester.tap(find.text('Resultados'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('JAGUARES DE NAPO'), findsWidgets);
  });

  testWidgets('ingreso con la cuenta de prueba muestra el estado y las salas', (tester) async {
    _phone(tester);
    await tester.pumpWidget(const RunaFire());
    await _waitFor(tester, find.text('INGRESAR'));
    await tester.pump(const Duration(milliseconds: 1200));

    await tester.ensureVisible(find.byKey(const ValueKey('welcome-login')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('welcome-login')));
    await _waitFor(tester, find.text('ENTRAR CON LA CUENTA DE PRUEBA'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('ENTRAR CON LA CUENTA DE PRUEBA'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ENTRAR CON LA CUENTA DE PRUEBA'));
    await _waitFor(tester, find.text('Inscripción'));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text('Inscripción'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('RF-2026-0142'), findsOneWidget);
    expect(find.text('4518293'), findsOneWidget);
    expect(find.text('PARTIDA 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Perfil: ID de Free Fire del capitán vinculado y cierre de sesión.
    await tester.tap(find.byKey(const ValueKey('open-profile')).first);
    await _waitFor(tester, find.byKey(const ValueKey('game-card')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('512 884 103'), findsOneWidget);
    expect(find.text('Cuenta de prueba'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('profile-sign-out')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('profile-sign-out')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Cerrar sesión').last);
    for (var i = 0; i < 30 && find.byKey(const ValueKey('game-card')).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('game-card')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el álbum abre el visor a pantalla completa', (tester) async {
    _phone(tester);

    const album = Album(
      id: 'album-prueba',
      name: 'Álbum de prueba',
      photos: [
        Photo(id: 'foto-1', asset: 'assaets/paisaje.webp', caption: 'Primera foto', albumId: 'album-prueba'),
        Photo(id: 'foto-2', asset: 'assaets/cup.png', caption: 'Segunda foto', albumId: 'album-prueba'),
      ],
    );

    final state = AppState();
    addTearDown(state.dispose);
    await state.favorites.load();

    await tester.pumpWidget(
      RunaScope(
        state: state,
        child: MaterialApp(theme: buildRunaTheme(), home: const AlbumPage(album: album)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('ÁLBUM DE PRUEBA'), findsOneWidget);
    await tester.tap(find.byType(InkWell).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(PhotoViewerPage), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Primera foto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
