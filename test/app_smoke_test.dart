import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportflix/main.dart';
import 'package:sportflix/runa/ui/results_page.dart';
import 'package:sportflix/runa/account_store.dart';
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
    await _waitFor(tester, find.text('Ingresar'));

    // Portada de bienvenida.
    expect(find.text('Ingresar'), findsOneWidget);
    expect(find.text('Nacido orgullosamente en la Amazonía'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));

    await tester.ensureVisible(find.byKey(const ValueKey('welcome-guest')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('welcome-guest')));
    await _waitFor(tester, find.text('Inicio'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Inicio'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 5 módulos: Inicio · Competir · RUNA MATCH · Comunidad · Perfil (y las secciones de Competir/Comunidad).
    for (final key in ['nav-compete', 'section-registration', 'section-room', 'section-results', 'nav-match', 'nav-community', 'section-community', 'section-friends', 'section-challenges', 'section-feed', 'nav-profile', 'nav-home']) {
      await tester.tap(find.byKey(ValueKey(key)).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'destino $key');
    }

    // Resultados muestra el campeón del JSON incluido.
    await tester.tap(find.byKey(const ValueKey('nav-compete')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('section-results')).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(find.text('Jaguares de Napo').first, 250,
        scrollable: find.descendant(of: find.byType(ResultsPage), matching: find.byType(Scrollable)).first);
    expect(find.text('Jaguares de Napo'), findsWidgets);
  });

  testWidgets('el ingreso solo ofrece Google (sin cuenta de prueba)', (tester) async {
    _phone(tester);
    await tester.pumpWidget(const RunaFire());
    await _waitFor(tester, find.text('Ingresar'));
    await tester.pump(const Duration(milliseconds: 1200));

    await tester.ensureVisible(find.byKey(const ValueKey('welcome-login')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('welcome-login')));
    await _waitFor(tester, find.text('Inicia sesión'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Inicia sesión'), findsOneWidget);
    expect(find.textContaining('prueba'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sesión de Google sincronizada muestra la inscripción y el perfil', (tester) async {
    _phone(tester);
    final registration = await tester.runAsync(() async {
      final payload = await rootBundle.loadString('as/runa_fire.json');
      return Content.decode(payload)!.demoRegistration!;
    });
    SharedPreferences.setMockInitialValues(<String, Object>{
      AccountStore.sessionKey: jsonEncode({
        'codigo': 'capitan@gmail.com',
        'nombre': 'Capitán Jaguar',
        'demo': false,
        'correo': 'capitan@gmail.com',
        'token': 'tok-prueba',
      }),
      AccountStore.welcomeKey: true,
      AccountStore.remoteRegistrationsKey: jsonEncode([registration!.toJson()]),
    });
    await tester.pumpWidget(const RunaFire());
    await _waitFor(tester, find.byKey(const ValueKey('nav-compete')));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byKey(const ValueKey('nav-compete')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('section-registration')).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('RF-2026-0142'), findsOneWidget);
    expect(find.text('Partida 1'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Perfil gamer → ⚙️ Ajustes de la cuenta.
    await tester.tap(find.byKey(const ValueKey('open-profile')).first);
    await _waitFor(tester, find.byKey(const ValueKey('profile-settings')));
    await tester.tap(find.byKey(const ValueKey('profile-settings')).first);
    await _waitFor(tester, find.text('Cuenta de Google · sincronizada'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Cuenta de Google · sincronizada'), findsOneWidget);
    expect(find.textContaining('prueba'), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('profile-sign-out')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('profile-sign-out')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Saldrás de capitan@gmail.com.'), findsOneWidget);
    await tester.tap(find.text('Cerrar sesión').last);
    for (var i = 0; i < 30 && find.text('Cuenta de Google · sincronizada').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Cuenta de Google · sincronizada'), findsNothing);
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

    expect(find.text('Álbum de prueba'), findsOneWidget);
    await tester.tap(find.byType(InkWell).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(PhotoViewerPage), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Primera foto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
