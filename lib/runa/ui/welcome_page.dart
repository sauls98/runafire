import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../dates.dart';
import '../models.dart';
import '../theme.dart';
import 'login_page.dart';
import 'support_page.dart';
import 'widgets.dart';

/// Portada de bienvenida estilo Apple: fotos reales de los eventos en movimiento, velo oscuro, titular grande,
/// próximo evento en cristal y dos acciones (ingresar / explorar sin cuenta).
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key, required this.onGuest});

  final VoidCallback onGuest;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> with SingleTickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Widget _reveal(double start, Widget child) {
    final animation = CurvedAnimation(parent: _intro, curve: Interval(start, (start + 0.5).clamp(0, 1), curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(animation),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final content = state.content!;
    final brand = content.brand;
    final next = content.nextEvent;
    final open = content.openForRegistration.length;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xff07060a),
        body: Stack(
          fit: StackFit.expand,
          children: [
            RunaPhotoWall(photos: content.allPhotos),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.22, 0.5, 1],
                  colors: [Color(0xb307060a), Color(0x2607060a), Color(0xe607060a), Color(0xff07060a)],
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 14, 0),
                child: Row(
                  children: [
                    Image.asset(kRunaEmblem, width: 34, height: 34),
                    const SizedBox(width: 10),
                    Text(
                      'RUNA FIRE',
                      style: TextStyle(fontFamily: kDisplayFont, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 2.4, color: Colors.white.withOpacity(0.85)),
                    ),
                    const Spacer(),
                    DarkGlassButton(
                      icon: CupertinoIcons.chat_bubble_2_fill,
                      tooltip: 'Chat de soporte',
                      onPressed: () => pushPage(context, const SupportPage()),
                    ),
                  ],
                ),
              ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(24, 0, 24, bottom + 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _reveal(
                        0,
                        Text(
                          brand.region.split('·').first.trim().isEmpty ? 'Amazonía · Ecuador' : brand.region,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: Color(0xffffcf4a)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _reveal(
                        0.08,
                        const Text(
                          'Bienvenido a\nRuna Fire',
                          style: TextStyle(fontFamily: kDisplayFont, fontSize: 44, height: 1.0, fontWeight: FontWeight.w800, letterSpacing: -1.9, color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _reveal(
                        0.16,
                        Text(
                          brand.tagline,
                          style: TextStyle(fontSize: 17, height: 1.35, fontWeight: FontWeight.w500, letterSpacing: -0.3, color: Colors.white.withOpacity(0.86)),
                        ),
                      ),
                      const SizedBox(height: 2),
                      _reveal(
                        0.2,
                        Text(brand.origin, style: TextStyle(fontSize: 15, height: 1.4, letterSpacing: -0.2, color: Colors.white.withOpacity(0.55))),
                      ),
                      if (next != null) ...[
                        const SizedBox(height: 20),
                        _reveal(0.28, _NextEventGlass(event: next)),
                      ],
                      const SizedBox(height: 22),
                      _reveal(
                        0.36,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _PillButton(
                              key: const ValueKey('welcome-login'),
                              label: 'Ingresar',
                              light: true,
                              onPressed: () => pushPage(context, const LoginPage()),
                            ),
                            const SizedBox(height: 10),
                            _PillButton(
                              key: const ValueKey('welcome-guest'),
                              label: open > 0 ? 'Ver eventos · $open con inscripción abierta' : 'Explorar sin cuenta',
                              onPressed: widget.onGuest,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: Text(
                          'Ingresa con tu cuenta de Google para inscribirte,\narmar tu escuadra y recibir las claves de sala.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, height: 1.4, color: Colors.white.withOpacity(0.45)),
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
    );
  }
}

class _NextEventGlass extends StatelessWidget {
  const _NextEventGlass({required this.event});

  final EventItem event;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.09),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withOpacity(0.14), width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), gradient: RunaColors.goldGradient),
                child: const Icon(CupertinoIcons.calendar, color: Color(0xff1d1400), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Próximo evento', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white.withOpacity(0.6))),
                    const SizedBox(height: 2),
                    Text(
                      event.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: Colors.white),
                    ),
                    if (event.startsAt != null)
                      Text(countdownLabel(event.startsAt!), style: TextStyle(fontSize: 12.5, color: Colors.white.withOpacity(0.55))),
                  ],
                ),
              ),
              Icon(CupertinoIcons.chevron_right, size: 16, color: Colors.white.withOpacity(0.4)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón píldora: blanco (principal) o cristal (secundario).
class _PillButton extends StatelessWidget {
  const _PillButton({super.key, required this.label, required this.onPressed, this.light = false});

  final String label;
  final VoidCallback onPressed;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: light ? const Color(0xff1c1c1e) : Colors.white),
    );
    return Semantics(
      button: true,
      child: Pressable(
        scale: 0.97,
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: light ? 0 : 18, sigmaY: light ? 0 : 18),
            child: Container(
              height: 56,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: light ? Colors.white : Colors.white.withOpacity(0.12),
                borderRadius: BorderRadius.circular(999),
                border: light ? null : Border.all(color: Colors.white.withOpacity(0.18), width: 0.8),
              ),
              child: text,
            ),
          ),
        ),
      ),
    );
  }
}
