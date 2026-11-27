import 'package:flutter/material.dart';

/// Identidad visual Runa Fire, igual que el portal web
/// (`resources/views/portal/layout.blade.php` y `runafire-theme.css`):
/// dorado #f5a900 sobre negro tinta, fondo papel, tipografías Hunterra
/// (titulares), Rajdhani (etiquetas y botones) y GFF (texto).
class RunaColors {
  const RunaColors._();

  // Superficies: negro premium (fondo) y tarjetas grafito.
  static const paper = Color(0xff0a0907);
  static const card = Color(0xff17150f);
  static const soft = Color(0xff201d15);
  static const line = Color(0xff2c281d);
  static const lineStrong = Color(0xff3d372a);

  // Tinta (barras, bloques oscuros).
  static const ink = Color(0xff131310);
  static const ink2 = Color(0xff1d1d19);
  static const ink3 = Color(0xff2b2b25);

  // Dorado de marca.
  static const gold = Color(0xffffb800);
  static const gold2 = Color(0xffffc940);
  static const goldText = Color(0xffffc940);
  static const goldSoft = Color(0xff2a2110);

  // Texto.
  static const text = Color(0xfff5f2e7);
  static const muted = Color(0xffb3aa93);
  static const faint = Color(0xff7f7766);
  static const onInk = Color(0xffe9e2cf);
  static const onInkMuted = Color(0xffa69d88);

  // Estados.
  static const danger = Color(0xffe53935);
  static const dangerSoft = Color(0xff2b1212);
  static const ok = Color(0xff22c55e);
  static const okSoft = Color(0xff10261a);
  static const warn = Color(0xfff5b300);
  static const warnSoft = Color(0xff2a2108);
  static const info = Color(0xff4fa3f7);
  static const infoSoft = Color(0xff0f1f2e);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gold2, gold, Color(0xffd98f00)],
  );

  static const inkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xf2131310), Color(0xeb1d1d19)],
  );
}

/// Tokens compartidos de forma y movimiento para toda la experiencia móvil.
/// Las curvas y duraciones se mantienen breves y se anulan con Reducir movimiento.
@immutable
class RunaThemeTokens extends ThemeExtension<RunaThemeTokens> {
  const RunaThemeTokens({
    this.cardRadius = 24,
    this.modalRadius = 30,
    this.contentMaxWidth = 760,
    this.glassBlur = 18,
    this.microDuration = const Duration(milliseconds: 150),
    this.transitionDuration = const Duration(milliseconds: 300),
    this.expandDuration = const Duration(milliseconds: 380),
  });

  final double cardRadius;
  final double modalRadius;
  final double contentMaxWidth;
  final double glassBlur;
  final Duration microDuration;
  final Duration transitionDuration;
  final Duration expandDuration;

  static RunaThemeTokens of(BuildContext context) =>
      Theme.of(context).extension<RunaThemeTokens>() ?? const RunaThemeTokens();

  @override
  RunaThemeTokens copyWith({
    double? cardRadius,
    double? modalRadius,
    double? contentMaxWidth,
    double? glassBlur,
    Duration? microDuration,
    Duration? transitionDuration,
    Duration? expandDuration,
  }) =>
      RunaThemeTokens(
        cardRadius: cardRadius ?? this.cardRadius,
        modalRadius: modalRadius ?? this.modalRadius,
        contentMaxWidth: contentMaxWidth ?? this.contentMaxWidth,
        glassBlur: glassBlur ?? this.glassBlur,
        microDuration: microDuration ?? this.microDuration,
        transitionDuration: transitionDuration ?? this.transitionDuration,
        expandDuration: expandDuration ?? this.expandDuration,
      );

  @override
  RunaThemeTokens lerp(ThemeExtension<RunaThemeTokens>? other, double t) {
    if (other is! RunaThemeTokens) return this;
    Duration blend(Duration a, Duration b) => Duration(
        milliseconds:
            (a.inMilliseconds + (b.inMilliseconds - a.inMilliseconds) * t)
                .round());
    return RunaThemeTokens(
      cardRadius: cardRadius + (other.cardRadius - cardRadius) * t,
      modalRadius: modalRadius + (other.modalRadius - modalRadius) * t,
      contentMaxWidth:
          contentMaxWidth + (other.contentMaxWidth - contentMaxWidth) * t,
      glassBlur: glassBlur + (other.glassBlur - glassBlur) * t,
      microDuration: blend(microDuration, other.microDuration),
      transitionDuration: blend(transitionDuration, other.transitionDuration),
      expandDuration: blend(expandDuration, other.expandDuration),
    );
  }
}

/// Emblema oficial RF (corona dorada), en dos tamaños livianos.
const kRunaEmblem = 'assaets/runa/rf-emblem-192.png';
const kRunaEmblemLarge = 'assaets/runa/rf-emblem-512.png';

/// Radios como el portal: contenedores 20, elementos internos 12.
const kRunaRadius = 22.0;
const kRunaRadiusSm = 12.0;

/// Titulares grandes de marca.
const kHeroFont = 'Hunterra';

/// Títulos, etiquetas y botones: Inter (la misma del portal web), la tipografía más cercana a SF Pro de Apple.
/// Hunterra queda solo para el logotipo.
const kDisplayFont = 'Inter';

/// Texto de lectura: Inter, idéntica en Android y iPhone.
const String? kBodyFont = 'Inter';

const kRunaShadow = [
  BoxShadow(color: Color(0x40000000), blurRadius: 1, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x14ffb800), blurRadius: 28, offset: Offset(0, 10)),
];

ThemeData buildRunaTheme() {
  const scheme = ColorScheme.dark(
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
    brightness: Brightness.dark,
    colorScheme: scheme,
    fontFamily: kBodyFont,
    scaffoldBackgroundColor: RunaColors.paper,
    canvasColor: RunaColors.paper,
    dividerColor: RunaColors.line,
  );

  const display = TextStyle(
    fontFamily: kDisplayFont,
    fontWeight: FontWeight.w700,
    color: RunaColors.text,
    height: 1.15,
  );
  const hero = TextStyle(
    fontFamily: kDisplayFont,
    fontWeight: FontWeight.w800,
    color: RunaColors.text,
    height: 1.02,
  );
  const body = TextStyle(fontFamily: kBodyFont, color: RunaColors.text);

  return base.copyWith(
    extensions: const <ThemeExtension<dynamic>>[RunaThemeTokens()],
    textTheme: base.textTheme.copyWith(
      displayLarge: hero.copyWith(fontSize: 48, letterSpacing: -1.6),
      displayMedium: hero.copyWith(fontSize: 38, letterSpacing: -1.2),
      displaySmall: hero.copyWith(fontSize: 31, letterSpacing: -0.9),
      headlineMedium: display.copyWith(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.8),
      headlineSmall: display.copyWith(fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -0.6),
      titleLarge: display.copyWith(fontSize: 19.5, letterSpacing: -0.4),
      titleMedium: display.copyWith(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3),
      titleSmall: display.copyWith(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2),
      labelLarge: display.copyWith(fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: -0.1),
      labelMedium: display.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      labelSmall: display.copyWith(
          fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: RunaColors.muted),
      bodyLarge: body.copyWith(fontSize: 16, height: 1.5, letterSpacing: -0.2),
      bodyMedium:
          body.copyWith(fontSize: 14.5, height: 1.45, letterSpacing: -0.1, color: RunaColors.muted),
      bodySmall:
          body.copyWith(fontSize: 12.5, height: 1.4, color: RunaColors.faint),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: RunaColors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: RunaColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: kDisplayFont,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: RunaColors.text,
      ),
      iconTheme: IconThemeData(color: RunaColors.text),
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
    dividerTheme:
        const DividerThemeData(color: RunaColors.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: RunaColors.soft,
      contentTextStyle: const TextStyle(
          fontFamily: kBodyFont, color: Colors.white, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRunaRadiusSm)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: RunaColors.gold,
        foregroundColor: RunaColors.ink,
        disabledBackgroundColor: RunaColors.line,
        disabledForegroundColor: RunaColors.faint,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: RunaColors.gold,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: const BorderSide(color: Color(0x80ffb800)),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: RunaColors.goldText,
        textStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: RunaColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontWeight: FontWeight.w500,
          color: RunaColors.muted,
          letterSpacing: -0.1),
      floatingLabelStyle: const TextStyle(
          fontFamily: kDisplayFont,
          fontWeight: FontWeight.w600,
          color: RunaColors.goldText),
      hintStyle: const TextStyle(color: RunaColors.faint, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: RunaColors.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: RunaColors.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: RunaColors.gold, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: RunaColors.danger),
      ),
    ),
    iconTheme: const IconThemeData(color: RunaColors.text),
    dialogTheme: DialogTheme(
      backgroundColor: RunaColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRunaRadius)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: RunaColors.card,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: RunaColors.card,
      dragHandleColor: RunaColors.lineStrong,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: RunaColors.card,
      selectedColor: RunaColors.goldSoft,
      side: const BorderSide(color: RunaColors.line),
      labelStyle: const TextStyle(color: RunaColors.text, fontFamily: kDisplayFont, fontWeight: FontWeight.w600),
      checkmarkColor: RunaColors.gold,
      shape: const StadiumBorder(),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? RunaColors.ink : RunaColors.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? RunaColors.gold : RunaColors.soft),
    ),
    listTileTheme: const ListTileThemeData(textColor: RunaColors.text, iconColor: RunaColors.gold),
    popupMenuTheme: const PopupMenuThemeData(color: RunaColors.card, textStyle: TextStyle(color: RunaColors.text)),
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
      labelColor: RunaColors.gold,
      unselectedLabelColor: RunaColors.muted,
      indicatorColor: RunaColors.gold,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: RunaColors.line,
      labelStyle: TextStyle(
          fontFamily: kDisplayFont,
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: -0.2),
      unselectedLabelStyle: TextStyle(
          fontFamily: kDisplayFont,
          fontWeight: FontWeight.w500,
          fontSize: 15,
          letterSpacing: -0.2),
    ),
  );
}

/// Forma pública de botón recortado para usar fuera de los temas.
const kCutShape = StadiumBorder();
