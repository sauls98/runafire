import 'package:flutter/material.dart';

/// Identidad visual Runa Fire, igual que el portal web
/// (`resources/views/portal/layout.blade.php` y `runafire-theme.css`):
/// dorado #f5a900 sobre negro tinta, fondo papel, tipografías Hunterra
/// (titulares), Rajdhani (etiquetas y botones) y GFF (texto).
class RunaColors {
  const RunaColors._();

  // Superficies claras (contenido).
  static const paper = Color(0xfffbf9f4);
  static const card = Color(0xffffffff);
  static const soft = Color(0xfff6f3ea);
  static const line = Color(0xffece6d6);
  static const lineStrong = Color(0xffd9d1bc);

  // Tinta (barras, bloques oscuros).
  static const ink = Color(0xff0d0900);
  static const ink2 = Color(0xff1d1a12);
  static const ink3 = Color(0xff2b2618);

  // Dorado de marca.
  static const gold = Color(0xfff5a900);
  static const gold2 = Color(0xffffbb1f);
  static const goldText = Color(0xff9a6400);
  static const goldSoft = Color(0xfffff3d6);

  // Texto.
  static const text = Color(0xff1d1a12);
  static const muted = Color(0xff6b6250);
  static const faint = Color(0xff9a917c);
  static const onInk = Color(0xffe9e2cf);
  static const onInkMuted = Color(0xffa69d88);

  // Estados.
  static const danger = Color(0xffd7000f);
  static const dangerSoft = Color(0xfffff0f1);
  static const ok = Color(0xff0f8a3c);
  static const okSoft = Color(0xffe3f5eb);
  static const warn = Color(0xffb77900);
  static const warnSoft = Color(0xfffff8e6);
  static const info = Color(0xff1f6fb2);
  static const infoSoft = Color(0xffe6f0fa);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gold2, gold, Color(0xffd98f00)],
  );

  static const inkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xf20d0900), Color(0xeb1d1a12)],
  );
}

/// Emblema oficial RF (corona dorada), en dos tamaños livianos.
const kRunaEmblem = 'assaets/runa/rf-emblem-192.png';
const kRunaEmblemLarge = 'assaets/runa/rf-emblem-512.png';

/// Radios como el portal: contenedores 20, elementos internos 12.
const kRunaRadius = 22.0;
const kRunaRadiusSm = 12.0;

/// Titulares grandes de marca.
const kHeroFont = 'Hunterra';

/// Títulos, etiquetas, botones (siempre en mayúsculas en la web).
const kDisplayFont = 'Rajdhani';

/// Texto de lectura: fuente del sistema (SF Pro en iOS, Roboto en Android),
/// como las apps de Apple. GFF queda solo como recurso de marca.
const String? kBodyFont = null;

const kRunaShadow = [
  BoxShadow(color: Color(0x060d0900), blurRadius: 1, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x120d0900), blurRadius: 28, offset: Offset(0, 10)),
];

ThemeData buildRunaTheme() {
  const scheme = ColorScheme.light(
    primary: RunaColors.gold,
    onPrimary: RunaColors.ink,
    primaryContainer: RunaColors.goldSoft,
    onPrimaryContainer: RunaColors.goldText,
    secondary: RunaColors.ink,
    onSecondary: Colors.white,
    surface: RunaColors.paper,
    onSurface: RunaColors.text,
    surfaceContainerHighest: RunaColors.soft,
    onSurfaceVariant: RunaColors.muted,
    outline: RunaColors.lineStrong,
    outlineVariant: RunaColors.line,
    error: RunaColors.danger,
    onError: Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    fontFamily: kBodyFont,
    scaffoldBackgroundColor: RunaColors.paper,
    canvasColor: RunaColors.paper,
    dividerColor: RunaColors.line,
  );

  const display = TextStyle(
    fontFamily: kDisplayFont,
    fontWeight: FontWeight.w700,
    color: RunaColors.ink,
    height: 1.1,
  );
  const hero = TextStyle(
    fontFamily: kHeroFont,
    color: RunaColors.ink,
    height: 0.95,
  );
  const body = TextStyle(fontFamily: kBodyFont, color: RunaColors.text);

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: hero.copyWith(fontSize: 56, letterSpacing: 1),
      displayMedium: hero.copyWith(fontSize: 44, letterSpacing: 1),
      displaySmall: hero.copyWith(fontSize: 34, letterSpacing: 0.8),
      headlineMedium: display.copyWith(fontSize: 30, letterSpacing: 0.4),
      headlineSmall: display.copyWith(fontSize: 25, letterSpacing: 0.4),
      titleLarge: display.copyWith(fontSize: 21, letterSpacing: 0.4),
      titleMedium: display.copyWith(fontSize: 18, letterSpacing: 0.3),
      titleSmall: display.copyWith(fontSize: 15.5, letterSpacing: 0.3),
      labelLarge: display.copyWith(fontSize: 15.5, letterSpacing: 0.8),
      labelMedium: display.copyWith(fontSize: 13, letterSpacing: 1),
      labelSmall: display.copyWith(fontSize: 11.5, letterSpacing: 1.4, color: RunaColors.muted),
      bodyLarge: body.copyWith(fontSize: 15.5, height: 1.55),
      bodyMedium: body.copyWith(fontSize: 14, height: 1.5, color: RunaColors.muted),
      bodySmall: body.copyWith(fontSize: 12.5, height: 1.45, color: RunaColors.faint),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: RunaColors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: RunaColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: kDisplayFont,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: RunaColors.ink,
      ),
      iconTheme: IconThemeData(color: RunaColors.ink),
    ),
    cardTheme: CardTheme(
      color: RunaColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRunaRadius),
        side: const BorderSide(color: RunaColors.line),
      ),
    ),
    dividerTheme: const DividerThemeData(color: RunaColors.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: RunaColors.ink,
      contentTextStyle: const TextStyle(fontFamily: kBodyFont, color: Colors.white, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRunaRadiusSm)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: RunaColors.gold,
        foregroundColor: RunaColors.ink,
        disabledBackgroundColor: RunaColors.line,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: const _CutShape(),
        textStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: RunaColors.ink,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: const BorderSide(color: RunaColors.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        textStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: RunaColors.goldText,
        textStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: RunaColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: RunaColors.muted, letterSpacing: 0.5),
      floatingLabelStyle: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: RunaColors.goldText),
      hintStyle: const TextStyle(color: RunaColors.faint, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRunaRadiusSm),
        borderSide: const BorderSide(color: RunaColors.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRunaRadiusSm),
        borderSide: const BorderSide(color: RunaColors.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRunaRadiusSm),
        borderSide: const BorderSide(color: RunaColors.gold, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kRunaRadiusSm),
        borderSide: const BorderSide(color: RunaColors.danger),
      ),
    ),
    iconTheme: const IconThemeData(color: RunaColors.ink),
    dialogTheme: DialogTheme(
      backgroundColor: RunaColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRunaRadius)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: RunaColors.paper,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: RunaColors.paper,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: RunaColors.gold,
      linearTrackColor: RunaColors.line,
    ),
    tabBarTheme: const TabBarTheme(
      labelColor: RunaColors.ink,
      unselectedLabelColor: RunaColors.muted,
      indicatorColor: RunaColors.gold,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: RunaColors.line,
      labelStyle: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0.8),
      unselectedLabelStyle: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: 0.8),
    ),
  );
}

/// Esquinas recortadas en diagonal, como `.btn` del portal
/// (`clip-path: polygon(0 0, calc(100% - 12px) 0, 100% 12px, …)`).
class _CutShape extends BeveledRectangleBorder {
  const _CutShape()
      : super(
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
          ),
        );
}

/// Forma pública de botón recortado para usar fuera de los temas.
const kCutShape = BeveledRectangleBorder(
  borderRadius: BorderRadius.only(
    topRight: Radius.circular(12),
    bottomLeft: Radius.circular(12),
  ),
);
