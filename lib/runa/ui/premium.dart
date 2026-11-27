import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'widgets.dart';

/// Degradado cálido de acceso: dorado de marca → naranja (#FF762E).
const kWarmGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xffffbb1f), Color(0xfff5a900), Color(0xffff762e)],
);

/// Fondo con círculos geométricos superpuestos que flotan despacio.
/// [warm] pinta un degradado dorado/naranja completo (splash); si no,
/// usa el papel claro con círculos de color (login).
class OrbsBackground extends StatefulWidget {
  const OrbsBackground({super.key, this.warm = false, this.child});

  final bool warm;
  final Widget? child;

  @override
  State<OrbsBackground> createState() => _OrbsBackgroundState();
}

class _OrbsBackgroundState extends State<OrbsBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _drift =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) _drift.stop();
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: widget.warm
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xff2a1f0a), Color(0xff16110a), Color(0xff0a0907)],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xff0a0907), Color(0xff15120c)],
                  ),
          ),
        ),
        AnimatedBuilder(
          animation: _drift,
          builder: (context, _) => CustomPaint(painter: _OrbsPainter(_drift.value, warm: widget.warm)),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _OrbsPainter extends CustomPainter {
  _OrbsPainter(this.t, {required this.warm});

  final double t;
  final bool warm;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final phase = t * 2 * math.pi;
    void orb(Offset c, double r, List<Color> colors) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawCircle(c, r, Paint()..shader = RadialGradient(colors: colors).createShader(rect));
    }

    void ring(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = color,
      );
    }

    final a = Offset(w * 0.85 + math.sin(phase) * 18, h * 0.12 + math.cos(phase) * 14);
    final b = Offset(w * 0.08 + math.cos(phase) * 16, h * 0.42 + math.sin(phase) * 20);
    final c = Offset(w * 0.75 + math.sin(phase + 1.4) * 22, h * 0.88 + math.cos(phase + 1.4) * 12);

    if (warm) {
      orb(a, w * 0.55, [const Color(0xffffb800).withOpacity(0.16), const Color(0xffffb800).withOpacity(0)]);
      orb(b, w * 0.5, [const Color(0xffff762e).withOpacity(0.45), const Color(0xffff762e).withOpacity(0)]);
      orb(c, w * 0.6, [const Color(0xfff5a900).withOpacity(0.5), const Color(0xfff5a900).withOpacity(0)]);
      ring(Offset(w * 0.5, h * 0.42), w * 0.42, Colors.white.withOpacity(0.35));
      ring(Offset(w * 0.5, h * 0.42), w * 0.58, Colors.white.withOpacity(0.18));
    } else {
      orb(a, w * 0.6, [RunaColors.gold.withOpacity(0.38), RunaColors.gold.withOpacity(0)]);
      orb(b, w * 0.55, [const Color(0xffff762e).withOpacity(0.22), const Color(0xffff762e).withOpacity(0)]);
      orb(c, w * 0.7, [RunaColors.gold2.withOpacity(0.3), RunaColors.gold2.withOpacity(0)]);
      // Círculos sólidos pequeños superpuestos (formas geométricas).
      canvas.drawCircle(
        Offset(w * 0.86, h * 0.2),
        w * 0.16,
        Paint()..shader = kWarmGradient.createShader(Rect.fromCircle(center: Offset(w * 0.86, h * 0.2), radius: w * 0.16)),
      );
      canvas.drawCircle(Offset(w * 0.74, h * 0.26), w * 0.08, Paint()..color = const Color(0xffffb800).withOpacity(0.12));
      canvas.drawCircle(Offset(w * 0.1, h * 0.8), w * 0.12, Paint()..color = const Color(0xffff762e).withOpacity(0.18));
      ring(Offset(w * 0.86, h * 0.2), w * 0.24, RunaColors.gold.withOpacity(0.35));
      ring(Offset(w * 0.1, h * 0.8), w * 0.2, const Color(0xffff762e).withOpacity(0.25));
    }
  }

  @override
  bool shouldRepaint(_OrbsPainter old) => old.t != t || old.warm != warm;
}

/// Botón principal con degradado cálido, sombra de color y rebote al pulsar.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Pressable(
      scale: 0.97,
      onTap: enabled
          ? () {
              HapticFeedback.mediumImpact();
              onPressed!();
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled || busy ? 1 : 0.5,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            gradient: kWarmGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(color: const Color(0xffff762e).withOpacity(0.35), blurRadius: 24, offset: const Offset(0, 10)),
            ],
          ),
          child: Stack(
            children: [
              // Brillo superior sutil.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 28,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white.withOpacity(0.28), Colors.white.withOpacity(0)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: busy
                      ? const SizedBox(
                          key: ValueKey('busy'),
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                        )
                      : Row(
                          key: const ValueKey('label'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (leading != null) ...[leading!, const SizedBox(width: 12)],
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16.5,
                                  letterSpacing: 0.1,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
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

/// «G» de Google en sus cuatro colores, dibujada como texto (sin assets).
class GoogleGlyph extends StatelessWidget {
  const GoogleGlyph({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      child: ShaderMask(
        shaderCallback: (rect) => const SweepGradient(
          colors: [Color(0xffea4335), Color(0xfffbbc05), Color(0xff34a853), Color(0xff4285f4), Color(0xffea4335)],
          stops: [0.0, 0.3, 0.55, 0.8, 1.0],
        ).createShader(rect),
        child: Text(
          'G',
          style: TextStyle(fontSize: size * 0.62, fontWeight: FontWeight.w800, color: Colors.white, height: 1.05),
        ),
      ),
    );
  }
}

/// Splash estilo Apple: negro Runa Fire, el emblema sobre un brillo dorado que respira, «Runa Fire» y una línea de
/// carga fina. Continúa sin saltos la pantalla de arranque nativa (mismo fondo y emblema al centro).
class RunaSplash extends StatefulWidget {
  const RunaSplash({super.key});

  @override
  State<RunaSplash> createState() => _RunaSplashState();
}

class _RunaSplashState extends State<RunaSplash> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..forward();
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final emblem = CurvedAnimation(parent: _c, curve: const Interval(0, 0.6, curve: Curves.easeOutCubic));
    final text = CurvedAnimation(parent: _c, curve: const Interval(0.3, 1, curve: Curves.easeOutCubic));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xff07060a),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Brillo dorado que respira detrás del emblema.
            AnimatedBuilder(
              animation: _glow,
              builder: (context, _) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.12),
                    radius: 0.62 + _glow.value * 0.08,
                    colors: [const Color(0xffffb800).withOpacity(0.20 + _glow.value * 0.08), const Color(0x0007060a)],
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FadeTransition(
                    opacity: emblem,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.92, end: 1.0).animate(emblem),
                      child: Image.asset(kRunaEmblemLarge, width: 128, height: 128, cacheWidth: 384),
                    ),
                  ),
                  const SizedBox(height: 26),
                  FadeTransition(
                    opacity: text,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(text),
                      child: Column(
                        children: [
                          const Text(
                            'Runa Fire',
                            style: TextStyle(fontFamily: kDisplayFont, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'E-sport · Amazonía',
                            style: TextStyle(fontFamily: kBodyFont, fontSize: 15, fontWeight: FontWeight.w500, letterSpacing: -0.2, color: Colors.white.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Línea de carga fina, estilo Apple.
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 54,
              child: FadeTransition(
                opacity: text,
                child: Center(
                  child: SizedBox(
                    width: 120,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        backgroundColor: Colors.white.withOpacity(0.1),
                        valueColor: const AlwaysStoppedAnimation(Color(0xffffc940)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
