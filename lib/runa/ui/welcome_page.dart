import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../dates.dart';
import '../theme.dart';
import 'login_page.dart';
import 'widgets.dart';

/// Portada de bienvenida: la presentación de Runa Fire, como el hero del
/// portal web, con acceso a ingresar o explorar sin cuenta.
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

  Animation<double> _step(double start, double end) =>
      CurvedAnimation(parent: _intro, curve: Interval(start, end, curve: Curves.easeOutCubic));

  Widget _reveal(double start, Widget child) {
    final animation = _step(start, (start + 0.5).clamp(0, 1));
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(animation),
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
    final size = MediaQuery.sizeOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: RunaColors.paper,
        body: Stack(
          children: [
            // Ilustración «RUNA» de la web como fondo superior.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: size.height * 0.5,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assaets/runa/web/runa-header-m.jpg'),
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00fbf9f4), Color(0xfffbf9f4)],
                      stops: [0.5, 1],
                    ),
                  ),
                ),
              ),
            ),
            // Halo dorado.
            Positioned(
              right: -size.width * 0.35,
              top: -size.width * 0.3,
              child: IgnorePointer(
                child: Container(
                  width: size.width * 1.1,
                  height: size.width * 1.1,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [RunaColors.gold.withOpacity(0.22), RunaColors.gold.withOpacity(0)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: PageBody(
                      padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const BrandWordmark(size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: RunaColors.ink,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '🌿 ${brand.region.split('·').first.trim()}'.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: kDisplayFont,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    letterSpacing: 0.8,
                                    color: RunaColors.gold,
                                  ),
                                ),
                              ),
                              ),
                              ),
                            ],
                          ),
                          SizedBox(height: size.height * 0.04),
                          // Escuadra + sello, como el hero de la web.
                          _reveal(
                            0,
                            SizedBox(
                              height: (size.height * 0.3).clamp(180, 300),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // Halo dorado detrás del emblema.
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            RunaColors.gold.withOpacity(0.32),
                                            RunaColors.gold.withOpacity(0),
                                          ],
                                          stops: const [0.2, 0.72],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Positioned.fill(
                                    child: Padding(
                                      padding: EdgeInsets.all(18),
                                      child: RunaImage(
                                        asset: kRunaEmblemLarge,
                                        fit: BoxFit.contain,
                                        decodeWidth: 720,
                                        semanticLabel: 'Emblema oficial Runa Fire',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _reveal(
                            0.15,
                            Text(
                              brand.welcome.toUpperCase().replaceFirst('RUNA FIRE', '').trim(),
                              style: const TextStyle(
                                fontFamily: kDisplayFont,
                                fontWeight: FontWeight.w700,
                                fontSize: 20,
                                letterSpacing: 2,
                                color: RunaColors.text,
                              ),
                            ),
                          ),
                          _reveal(
                            0.2,
                            const Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: 'RUNA '),
                                  TextSpan(text: 'FIRE', style: TextStyle(color: RunaColors.gold)),
                                ],
                              ),
                              style: TextStyle(fontFamily: kHeroFont, fontSize: 64, height: 0.9, color: RunaColors.ink),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _reveal(
                            0.3,
                            Text(
                              brand.tagline.toUpperCase(),
                              style: const TextStyle(
                                fontFamily: kDisplayFont,
                                fontWeight: FontWeight.w700,
                                fontSize: 22,
                                height: 1.05,
                                color: RunaColors.goldText,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          _reveal(
                            0.35,
                            Text(
                              brand.origin,
                              style: const TextStyle(fontSize: 15, color: RunaColors.muted, height: 1.4),
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (next != null)
                            _reveal(
                              0.45,
                              InkPanel(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    DateBlock(date: next.date, size: 50),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'PRÓXIMO EVENTO',
                                            style: TextStyle(
                                              fontFamily: kDisplayFont,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11.5,
                                              letterSpacing: 1.6,
                                              color: RunaColors.gold,
                                            ),
                                          ),
                                          Text(
                                            next.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: kDisplayFont,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16.5,
                                              height: 1.1,
                                              color: Colors.white,
                                            ),
                                          ),
                                          if (next.startsAt != null)
                                            Text(
                                              countdownLabel(next.startsAt!),
                                              style: const TextStyle(fontSize: 12.5, color: RunaColors.onInkMuted),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 22),
                          _reveal(
                            0.55,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                CutButton(
                                  key: const ValueKey('welcome-login'),
                                  label: 'Ingresar',
                                  icon: CupertinoIcons.arrow_right_square,
                                  expand: true,
                                  onPressed: () => pushPage(context, const LoginPage()),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  key: const ValueKey('welcome-guest'),
                                  onPressed: widget.onGuest,
                                  icon: const Icon(CupertinoIcons.compass, size: 20),
                                  label: Text(
                                    open > 0
                                        ? 'VER EVENTOS · $open CON INSCRIPCIÓN ABIERTA'
                                        : 'EXPLORAR SIN CUENTA',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Center(
                            child: Text(
                              'Ingresa con el código de inscripción de tu escuadra\npara ver estado, salas y cronograma.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: RunaColors.faint, height: 1.4),
                            ),
                          ),
                        ],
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
