import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../content_repository.dart';
import '../dates.dart';
import '../models.dart';
import '../theme.dart';

// ===========================================================================
// Estructura
// ===========================================================================

/// Margen lateral y ancho máximo de lectura.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final tokens = RunaThemeTokens.of(context);
    final horizontalInset = screenWidth < 360 ? 14.0 : 20.0;
    final maxContentWidth =
        screenWidth >= 1100 ? tokens.contentMaxWidth : 640.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxContentWidth),
        child: Padding(
          padding: padding ?? EdgeInsets.symmetric(horizontal: horizontalInset),
          child: child,
        ),
      ),
    );
  }
}

/// Barra superior de cristal esmerilado (estilo iOS): el contenido se
/// desliza por debajo y se ve desenfocado. Usar con
/// `extendBodyBehindAppBar: true` y [TopInset] al inicio del contenido.
class RunaTopBar extends StatelessWidget implements PreferredSizeWidget {
  const RunaTopBar({
    super.key,
    required this.title,
    this.onNotifications,
    this.onSupport,
    this.showBrand = false,
    this.bottom,
  });

  final String title;
  final VoidCallback? onNotifications;
  final VoidCallback? onSupport;
  final bool showBrand;

  /// Fila de secciones del módulo (p. ej. Eventos · Mi inscripción · Resultados).
  final Widget? bottom;

  static const bottomHeight = 50.0;

  @override
  Size get preferredSize => Size.fromHeight(58 + (bottom == null ? 0 : bottomHeight));

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final unread = state.unreadNotices;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
            sigmaX: RunaThemeTokens.of(context).glassBlur,
            sigmaY: RunaThemeTokens.of(context).glassBlur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: RunaColors.paper.withOpacity(0.82),
            border: Border(
                bottom: BorderSide(
                    color: RunaColors.gold.withOpacity(0.18), width: 0.6)),
          ),
          child: AppBar(
            toolbarHeight: 58,
            backgroundColor: Colors.transparent,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            titleSpacing: 16,
            bottom: bottom == null ? null : PreferredSize(preferredSize: const Size.fromHeight(bottomHeight), child: bottom!),
            title: showBrand
                ? const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: BrandWordmark())
                : Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            letterSpacing: -0.4,
                            color: RunaColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
            actions: [
              if (onSupport != null)
                GlassIconButton(
                  tooltip: 'Soporte',
                  icon: CupertinoIcons.chat_bubble_2,
                  onPressed: onSupport!,
                ),
              if (onNotifications != null)
                GlassIconButton(
                  tooltip: unread > 0
                      ? '$unread notificaciones sin leer'
                      : 'Notificaciones',
                  icon: CupertinoIcons.bell,
                  badge: unread,
                  onPressed: onNotifications!,
                ),
              const _ProfileButton(),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón redondo translúcido con insignia opcional y efecto de pulsación.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.badge = 0,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip ?? '',
        child: Pressable(
          onTap: () {
            HapticFeedback.selectionClick();
            onPressed();
          },
          // El círculo queda fijo y la insignia flota en su esquina superior derecha (no deforma ni corre el ícono).
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: RunaColors.card.withOpacity(0.9),
                    border: Border.all(color: RunaColors.gold.withOpacity(0.25), width: 0.8),
                    boxShadow: const [BoxShadow(color: Color(0x140d0900), blurRadius: 12, offset: Offset(0, 4))],
                  ),
                  child: Icon(icon, size: 21, color: RunaColors.text),
                ),
                if (badge > 0)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: RunaColors.danger,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: RunaColors.paper, width: 1.5),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, height: 1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Acceso al perfil: foto de Google, iniciales o silueta si no hay sesión.
class _ProfileButton extends StatelessWidget {
  const _ProfileButton();

  @override
  Widget build(BuildContext context) {
    final session = RunaScope.of(context).account.session;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: 'Mi perfil',
        child: Pressable(
          onTap: () {
            HapticFeedback.selectionClick();
            // El perfil es una pestaña: se vuelve a la raíz y se abre.
            Navigator.of(context).popUntil((route) => route.isFirst);
            RunaScope.of(context).tab.value = RunaTab.profile;
          },
          child: Container(
            key: const ValueKey('open-profile'),
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: session == null ? null : RunaColors.goldGradient,
              color: session == null ? RunaColors.card : null,
              boxShadow: const [
                BoxShadow(
                    color: Color(0x140d0900),
                    blurRadius: 12,
                    offset: Offset(0, 4))
              ],
            ),
            child: UserAvatar(session: session, size: 36),
          ),
        ),
      ),
    );
  }
}

/// Avatar del jugador: foto de Gmail con respaldo de iniciales.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.session, this.size = 40});

  final AccountSession? session;
  final double size;

  @override
  Widget build(BuildContext context) {
    final current = session;
    Widget fallback() => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: current == null ? RunaColors.card : null,
            gradient: current == null
                ? null
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xff2e2715), RunaColors.ink],
                  ),
          ),
          child: current == null
              ? Icon(CupertinoIcons.person_fill,
                  size: size * 0.52, color: RunaColors.gold)
              : Text(
                  current.initials,
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.4,
                    height: 1,
                    color: RunaColors.gold,
                  ),
                ),
        );
    // La foto de jugador (Ajustes → la de las inscripciones) manda sobre la de Google.
    final own = current == null ? null : context.dependOnInheritedWidgetOfExactType<RunaScope>()?.notifier?.playerPhoto;
    if (own != null) {
      return ClipOval(child: Image.memory(own, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true));
    }
    final url = current?.photoUrl;
    if (url == null || url.isEmpty) return fallback();
    return ClipOval(
      child: Image(
        image: ResizeImage(CachedNetworkImageProvider(url), width: (size * 3).round(), policy: ResizeImagePolicy.fit),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      ),
    );
  }
}

/// Reduce ligeramente el widget al pulsarlo (sensación «iOS»).
class Pressable extends StatefulWidget {
  const Pressable(
      {super.key, required this.child, this.onTap, this.scale = 0.95});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value && mounted) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final tokens = RunaThemeTokens.of(context);
    return Semantics(
      button: widget.onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: widget.onTap == null ? null : (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: reduceMotion
              ? Duration.zero
              : (_down
                  ? tokens.microDuration
                  : const Duration(milliseconds: 240)),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Icono tipo app de iOS: cuadrado redondeado con degradado y brillo
/// superior, o versión translúcida (`soft`).
class AppIcon extends StatelessWidget {
  const AppIcon(
      {super.key,
      required this.icon,
      this.size = 42,
      this.soft = false,
      this.tint = RunaColors.gold});

  final IconData icon;
  final double size;
  final bool soft;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.3);
    if (soft) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: tint.withOpacity(0.14),
          border: Border.all(color: tint.withOpacity(0.24), width: 0.8),
        ),
        child: Icon(icon,
            size: size * 0.5, color: Color.lerp(tint, Colors.white, 0.2)),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff2e2715), RunaColors.ink],
        ),
        boxShadow: [
          BoxShadow(
              color: RunaColors.gold.withOpacity(0.28),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size * 0.5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(size * 0.3)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(0.16),
                    Colors.white.withOpacity(0)
                  ],
                ),
              ),
            ),
          ),
          ShaderMask(
            shaderCallback: (rect) =>
                RunaColors.goldGradient.createShader(rect),
            child: Icon(icon, size: size * 0.5, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Contenedor de cristal: desenfoca lo que hay detrás.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 24,
    this.opacity = 0.62,
    this.color = RunaColors.card,
    this.blur = 22,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final double opacity;
  final Color color;
  final double blur;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [
          BoxShadow(
              color: Color(0x1f0d0900), blurRadius: 30, offset: Offset(0, 12))
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: r,
              color: color.withOpacity(opacity),
              border:
                  Border.all(color: RunaColors.gold.withOpacity(0.18), width: 0.8),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Fondo «premium»: papel con resplandores dorado y verde muy desenfocados.
class RunaBackdrop extends StatelessWidget {
  const RunaBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    Widget blob(Color color, double d) => Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
          ),
        );
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: RunaColors.paper)),
        Positioned(
          top: -size.width * 0.35,
          right: -size.width * 0.3,
          child: blob(RunaColors.gold.withOpacity(0.20), size.width * 1.1),
        ),
        Positioned(
          bottom: -size.width * 0.4,
          left: -size.width * 0.4,
          child:
              blob(const Color(0xff6f8f4e).withOpacity(0.14), size.width * 1.2),
        ),
        Positioned(
          top: size.height * 0.42,
          right: -size.width * 0.5,
          child: blob(RunaColors.gold2.withOpacity(0.10), size.width),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// Espacio bajo la barra superior translúcida (incluye la barra de estado).
class TopInset extends StatelessWidget {
  const TopInset({super.key, this.extra = 0});

  final double extra;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.paddingOf(context).top + extra);
}

/// Espacio sobre la barra inferior flotante.
class BottomInset extends StatelessWidget {
  const BottomInset({super.key, this.extra = 16});

  final double extra;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.paddingOf(context).bottom + extra);
}

/// Logotipo «RUNA FIRE» con emblema.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.onDark = false, this.size = 22});

  final bool onDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(kRunaEmblem,
            width: size + 14, height: size + 14, cacheWidth: 128),
        const SizedBox(width: 9),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                  text: 'RUNA ',
                  style:
                      TextStyle(color: onDark ? Colors.white : RunaColors.text)),
              const TextSpan(
                  text: 'FIRE', style: TextStyle(color: RunaColors.gold)),
            ],
          ),
          style: TextStyle(
              fontFamily: kHeroFont, fontSize: size, letterSpacing: 1),
        ),
      ],
    );
  }
}

/// Título de sección estilo portal: «PRÓXIMOS **EVENTOS**».
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.accent = '',
    this.lead,
    this.action,
    this.onAction,
    this.dark = false,
  });

  final String title;
  final String accent;
  final String? lead;
  final String? action;
  final VoidCallback? onAction;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: title),
                      if (accent.isNotEmpty) const TextSpan(text: ' '),
                      if (accent.isNotEmpty)
                        TextSpan(
                            text: accent,
                            style: const TextStyle(color: RunaColors.gold)),
                    ],
                  ),
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                    height: 1.1,
                    letterSpacing: -0.8,
                    color: dark ? Colors.white : RunaColors.text,
                  ),
                ),
                if (lead != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    lead!,
                    style: TextStyle(
                        fontSize: 13.5,
                        color: dark ? RunaColors.onInkMuted : RunaColors.muted),
                  ),
                ],
              ],
            ),
          ),
          if (action != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: dark ? RunaColors.gold : RunaColors.goldText,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(action!, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, letterSpacing: -0.2)),
                  const SizedBox(width: 2),
                  const Icon(CupertinoIcons.chevron_right, size: 16),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Contenedor blanco con esquinas suaves y barra dorada superior (`.panel`).
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.accent = true,
    this.color = RunaColors.card,
    this.borderColor = RunaColors.line,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool accent;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final radius =
        BorderRadius.circular(RunaThemeTokens.of(context).cardRadius);
    // Blanco translúcido con borde de luz: deja intuir el fondo como el
    // cristal de iOS sin el coste de desenfocar cada tarjeta.
    final fill =
        color == RunaColors.card ? RunaColors.card.withOpacity(0.92) : color;
    final edge = borderColor == RunaColors.line
        ? RunaColors.soft
        : borderColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: Border.all(color: edge),
        boxShadow: kRunaShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Stack(
            children: [
              Padding(padding: padding, child: child),
              if (accent)
                Positioned(
                  left: 26,
                  top: 0,
                  child: Container(
                    width: 52,
                    height: 4,
                    decoration: const BoxDecoration(
                      gradient: RunaColors.goldGradient,
                      borderRadius:
                          BorderRadius.vertical(bottom: Radius.circular(4)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloque oscuro (`.section.is-dark`, `.hero-community`).
class InkPanel extends StatelessWidget {
  const InkPanel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(18),
      this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(kRunaRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RunaColors.inkGradient,
        borderRadius: radius,
        border: Border.all(color: RunaColors.gold.withOpacity(0.45)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x330d0900), blurRadius: 34, offset: Offset(0, 14))
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

// ===========================================================================
// Botones y etiquetas
// ===========================================================================

/// Botón con esquinas recortadas (`.btn`). Dorado por defecto.
class CutButton extends StatelessWidget {
  const CutButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.dark = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool dark;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed!();
            },
      style: FilledButton.styleFrom(
        backgroundColor: dark ? RunaColors.ink : RunaColors.gold,
        foregroundColor: dark ? Colors.white : RunaColors.ink,
        shape: kCutShape,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(
              child:
                  Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

enum TagTone { neutral, gold, ok, warn, danger, info, ink }

/// Etiqueta tipo píldora (`.tag`).
class Tag extends StatelessWidget {
  const Tag(
      {super.key, required this.label, this.tone = TagTone.neutral, this.icon});

  final String label;
  final TagTone tone;
  final IconData? icon;

  (Color, Color) get _colors {
    switch (tone) {
      case TagTone.gold:
        return (RunaColors.gold, RunaColors.ink);
      case TagTone.ok:
        return (RunaColors.okSoft, RunaColors.ok);
      case TagTone.warn:
        return (RunaColors.warnSoft, RunaColors.warn);
      case TagTone.danger:
        return (RunaColors.dangerSoft, RunaColors.danger);
      case TagTone.info:
        return (RunaColors.infoSoft, RunaColors.info);
      case TagTone.ink:
        return (RunaColors.ink, RunaColors.gold);
      case TagTone.neutral:
        return (const Color(0xfff0ede4), const Color(0xff4a4433));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _colors;
    return Container(
      // Ancho máximo acotado: la etiqueta puede ir dentro de un Stack sin
      // restricciones y aun así recortar el texto con «…».
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4)
          ],
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: -0.1,
                color: fg,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtros tipo chip (`.chip`): negro con texto dorado cuando está activo.
class ChipFilters extends StatelessWidget {
  const ChipFilters({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.counts,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<int>? counts;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Chip(
                label: labels[i],
                count: counts?[i],
                active: i == index,
                onTap: () {
                  if (i == index) return;
                  HapticFeedback.selectionClick();
                  onChanged(i);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
      {required this.label,
      required this.active,
      required this.onTap,
      this.count});

  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active ? RunaColors.gold : RunaColors.card,
        shape: StadiumBorder(
            side: BorderSide(
                color: active ? RunaColors.gold : RunaColors.lineStrong)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    letterSpacing: -0.1,
                    color: active ? RunaColors.ink : RunaColors.text,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: active ? RunaColors.ink : RunaColors.soft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: active ? RunaColors.gold : RunaColors.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Aviso con borde izquierdo de color (`.notice`).
class NoticeBox extends StatelessWidget {
  const NoticeBox({
    super.key,
    required this.title,
    required this.message,
    this.tone = TagTone.gold,
    this.icon,
    this.onTap,
  });

  final String title;
  final String message;
  final TagTone tone;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (tone) {
      TagTone.danger => (
          RunaColors.dangerSoft,
          RunaColors.danger,
          const Color(0xff7a0009)
        ),
      TagTone.ok => (RunaColors.okSoft, RunaColors.ok, const Color(0xff0b5a28)),
      TagTone.info => (
          RunaColors.infoSoft,
          RunaColors.info,
          const Color(0xff0f3d66)
        ),
      _ => (RunaColors.warnSoft, RunaColors.gold, RunaColors.text),
    };
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(kRunaRadiusSm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
              border: Border(left: BorderSide(color: border, width: 4))),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon,
                      size: 20,
                      color: border == RunaColors.gold
                          ? RunaColors.goldText
                          : border),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        letterSpacing: -0.1,
                        color: fg,
                      ),
                    ),
                    if (message.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(message,
                          style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: fg.withOpacity(0.85))),
                    ],
                  ],
                ),
              ),
              if (onTap != null)
                Icon(CupertinoIcons.chevron_right, color: fg.withOpacity(0.6)),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Cabeceras
// ===========================================================================

/// Cabecera de página con la ilustración «RUNA» del portal y un velo papel.
class PageHero extends StatelessWidget {
  const PageHero({
    super.key,
    required this.kicker,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String kicker;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: RunaColors.soft,
        image: DecorationImage(
          image: AssetImage('assaets/runa/web/runa-header-m.jpg'),
          colorFilter: ColorFilter.mode(Color(0x99000000), BlendMode.darken),
          fit: BoxFit.cover,
          alignment: Alignment.centerRight,
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xf20a0907), Color(0xc00a0907), Color(0x660a0907)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kicker.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        letterSpacing: 0.6,
                        color: RunaColors.goldText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        style: const TextStyle(
                            fontFamily: kHeroFont,
                            fontSize: 34,
                            height: 0.95,
                            color: RunaColors.text),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 8),
                      Text(subtitle!,
                          style: const TextStyle(
                              fontSize: 13.5,
                              color: RunaColors.muted,
                              height: 1.4)),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Datos
// ===========================================================================

/// Franja de estadísticas negra con etiquetas doradas (`.stats-strip`).
class StatStrip extends StatelessWidget {
  const StatStrip({super.key, required this.items});

  final List<(String label, String value)> items;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(kRunaRadius),
      child: ColoredBox(
        color: RunaColors.ink,
        child: IntrinsicHeight(
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  const VerticalDivider(width: 1, color: Color(0x1affffff)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].$1.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                            letterSpacing: 0.6,
                            color: RunaColors.gold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            items[i].$2,
                            style: const TextStyle(
                              fontFamily: kDisplayFont,
                              fontWeight: FontWeight.w700,
                              fontSize: 24,
                              color: Colors.white,
                              height: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Contador del evento con su texto: «Inscripciones abren en», «cierran en» o «El torneo arranca en».
class EventCountdown extends StatelessWidget {
  const EventCountdown({super.key, required this.event, this.compact = false, this.dark = true});

  final EventItem event;
  final bool compact;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final countdown = event.countdown;
    if (countdown == null) return const SizedBox.shrink();
    final (label, target) = countdown;
    final closing = label.contains('cierran');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(closing ? CupertinoIcons.timer : CupertinoIcons.hourglass, size: 15, color: closing ? const Color(0xff3ddc6c) : RunaColors.gold),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label.toUpperCase(),
                style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 12.5, letterSpacing: 0.6, color: dark ? Colors.white.withOpacity(0.85) : RunaColors.text),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CountdownBlocks(target: target, compact: compact),
      ],
    );
  }
}

/// Cuenta atrás en bloques (`.countdown`). Se actualiza cada segundo solo
/// mientras está visible en pantalla.
class CountdownBlocks extends StatefulWidget {
  const CountdownBlocks(
      {super.key, required this.target, this.compact = false});

  final DateTime target;
  final bool compact;

  @override
  State<CountdownBlocks> createState() => _CountdownBlocksState();
}

class _CountdownBlocksState extends State<CountdownBlocks> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = widget.target.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    final parts = [
      (left.inDays.toString(), 'días'),
      ((left.inHours % 24).toString().padLeft(2, '0'), 'horas'),
      ((left.inMinutes % 60).toString().padLeft(2, '0'), 'min'),
      ((left.inSeconds % 60).toString().padLeft(2, '0'), 'seg'),
    ];
    final size = widget.compact ? 22.0 : 30.0;
    return Semantics(
      label: countdownLabel(widget.target),
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                padding:
                    EdgeInsets.symmetric(vertical: widget.compact ? 8 : 11),
                decoration: BoxDecoration(
                  color: RunaColors.ink,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0x1fffffff)),
                ),
                child: Column(
                  children: [
                    Text(
                      parts[i].$1,
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: size,
                        height: 1,
                        color: RunaColors.gold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      parts[i].$2.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                        letterSpacing: -0.1,
                        color: RunaColors.onInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Barra de ocupación de cupos.
class SlotsBar extends StatelessWidget {
  const SlotsBar({super.key, required this.event, this.dark = false});

  final EventItem event;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final ratio = event.occupancy;
    if (ratio == null) return const SizedBox.shrink();
    final left = event.slotsLeft ?? 0;
    final almostFull = ratio >= 0.75;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '${event.registered}/${event.slots} CUPOS',
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: -0.1,
                color: dark ? Colors.white : RunaColors.text,
              ),
            ),
            const Spacer(),
            Text(
              left == 0
                  ? 'COMPLETO'
                  : (almostFull ? '¡QUEDAN $left!' : 'QUEDAN $left'),
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                letterSpacing: -0.1,
                color: almostFull
                    ? RunaColors.danger
                    : (dark ? RunaColors.gold : RunaColors.goldText),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: dark ? const Color(0x26ffffff) : RunaColors.line,
            color: almostFull ? RunaColors.danger : RunaColors.gold,
          ),
        ),
      ],
    );
  }
}

/// Bloque de fecha (día grande + mes).
class DateBlock extends StatelessWidget {
  const DateBlock({super.key, required this.date, this.size = 58});

  final DateTime? date;
  final double size;

  @override
  Widget build(BuildContext context) {
    final day = date;
    return Container(
      width: size,
      height: size + 4,
      decoration: BoxDecoration(
        color: RunaColors.ink,
        borderRadius: BorderRadius.circular(12),
      ),
      child: day == null
          ? const Icon(CupertinoIcons.calendar_badge_minus,
              color: RunaColors.gold)
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  formatDayNumber(day),
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.44,
                    height: 1,
                    color: RunaColors.gold,
                  ),
                ),
                Text(
                  formatMonthShort(day).toUpperCase(),
                  style: const TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    letterSpacing: 0.6,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Línea de información con icono.
class InfoLine extends StatelessWidget {
  const InfoLine(
      {super.key,
      required this.icon,
      required this.text,
      this.dark = false,
      this.maxLines = 2});

  final IconData icon;
  final String text;
  final bool dark;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon,
              size: 16, color: dark ? RunaColors.gold : RunaColors.goldText),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  color: dark ? RunaColors.onInk : RunaColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Imágenes
// ===========================================================================

/// Imagen de asset con decodificación reducida (`cacheWidth`) para no cargar
/// la memoria del teléfono con fotos a resolución completa.
/// Imagen incluida en la app (`assaets/…`) o descargada del servidor (`https://…`, contenido de la API).
/// Las de red quedan en la caché de imágenes de Flutter mientras la app está abierta.
ImageProvider runaImageProvider(String source, {int? cacheWidth}) {
  final isRemote =
      source.startsWith('http://') || source.startsWith('https://');
  final ImageProvider<Object> base = isRemote
      ? CachedNetworkImageProvider(source) as ImageProvider<Object>
      : AssetImage(source) as ImageProvider<Object>;
  return cacheWidth == null
      ? base
      : ResizeImage(base, width: cacheWidth, policy: ResizeImagePolicy.fit);
}

class RunaImage extends StatelessWidget {
  const RunaImage({
    super.key,
    required this.asset,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.semanticLabel,
    this.decodeWidth,
    this.alignment = Alignment.center,
  });

  final String asset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final String? semanticLabel;
  final int? decodeWidth;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    if (asset.isEmpty) return _placeholder();
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final cache = decodeWidth ??
        (width != null && width!.isFinite ? (width! * dpr).round() : 900);
    final image = Image(
      image: runaImageProvider(asset, cacheWidth: cache),
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => _placeholder(),
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          child: child,
        );
      },
    );
    if (radius <= 0) return image;
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient:
            const LinearGradient(colors: [RunaColors.ink, Color(0xff3a2c00)]),
        borderRadius: radius > 0 ? BorderRadius.circular(radius) : null,
      ),
      alignment: Alignment.center,
      child: const Text('RF',
          style: TextStyle(
              fontFamily: kHeroFont, fontSize: 28, color: RunaColors.gold)),
    );
  }
}

class PhotoTile extends StatelessWidget {
  const PhotoTile(
      {super.key,
      required this.photo,
      required this.favorite,
      required this.onTap});

  final Photo photo;
  final bool favorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: photo.caption.isEmpty ? 'Abrir foto' : photo.caption,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RunaImage(asset: photo.thumb, decodeWidth: 360),
            if (favorite)
              const Positioned(
                right: 6,
                top: 6,
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: Color(0xcc0d0900),
                  child: Icon(CupertinoIcons.heart_fill,
                      size: 15, color: RunaColors.gold),
                ),
              ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.active,
    required this.onPressed,
    this.semanticLabel = 'Favorito',
    this.size = 24,
    this.color,
  });

  final bool active;
  final VoidCallback onPressed;
  final String semanticLabel;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () {
        HapticFeedback.lightImpact();
        onPressed();
      },
      tooltip: semanticLabel,
      iconSize: size,
      visualDensity: VisualDensity.compact,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          active ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
          key: ValueKey(active),
          size: size,
          color: active ? RunaColors.gold : (color ?? RunaColors.muted),
        ),
      ),
    );
  }
}

// ===========================================================================
// Estados
// ===========================================================================

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      decoration: BoxDecoration(
        color: RunaColors.card,
        borderRadius: BorderRadius.circular(kRunaRadius),
        border: Border.all(color: RunaColors.lineStrong),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
                color: RunaColors.goldSoft,
                borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: RunaColors.goldText, size: 28),
          ),
          const SizedBox(height: 14),
          Text(title.toUpperCase(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            CutButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: CupertinoIcons.wifi_slash,
        title: 'Sin conexión',
        message: message,
        actionLabel: 'Reintentar',
        onAction: onRetry,
      ),
    );
  }
}

/// Indicador de la fuente del contenido (nube / dispositivo / app).
class SourceBadge extends StatelessWidget {
  const SourceBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final origin = state.origin;
    if (origin == null) return const SizedBox.shrink();
    final updated = state.updatedAt;
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = updated == null || updated.millisecondsSinceEpoch == 0
        ? ''
        : ' · ${two(updated.day)}/${two(updated.month)} ${two(updated.hour)}:${two(updated.minute)}';
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          origin.isLive
              ? CupertinoIcons.cloud
              : CupertinoIcons.checkmark_circle,
          size: 15,
          color: RunaColors.faint,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '${origin.label}$stamp',
            style: const TextStyle(fontSize: 12, color: RunaColors.faint),
          ),
        ),
      ],
    );
  }
}

/// Pie de página con la ilustración del portal.
class BrandFooter extends StatelessWidget {
  const BrandFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final brand = RunaScope.of(context).content?.brand ?? const Brand();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 34, 18, 22),
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assaets/runa/web/runa-footer-m.jpg'),
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
          colorFilter: ColorFilter.mode(Color(0xd90a0907), BlendMode.srcATop),
        ),
      ),
      child: Column(
        children: [
          const BrandWordmark(size: 20),
          const SizedBox(height: 6),
          Text(
            brand.origin.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: kDisplayFont,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              letterSpacing: 0.6,
              color: RunaColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          const SourceBadge(),
        ],
      ),
    );
  }
}

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 90, this.radius = kRunaRadius});

  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_controller),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
            color: RunaColors.line,
            borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

void showRunaSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error
                  ? CupertinoIcons.exclamationmark_circle
                  : CupertinoIcons.checkmark_circle,
              color: error ? const Color(0xffff8a80) : RunaColors.gold,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// Abre una página con la transición del tema.
Future<T?> pushPage<T>(BuildContext context, Widget page) {
  // Un SnackBar visible durante la transición se pinta en ambas pantallas
  // (Hero duplicado): se retira antes de navegar.
  ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
  return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));
}
