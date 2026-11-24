import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../google_auth.dart';
import '../theme.dart';
import 'premium.dart';
import 'widgets.dart';

/// Inicio de sesión con Gmail sobre una tarjeta de cristal.
///
/// Mientras la API no valide el `id_token`, la sesión queda marcada como
/// demostración y muestra la inscripción de ejemplo.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  void _finish(String name) {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    // Tras la transición: si se muestra durante ella, ambas pantallas pintan
    // el mismo SnackBar (Hero duplicado).
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('¡Bienvenido, $name!')));
    });
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final state = RunaScope.of(context);
    try {
      final account = await state.google.signIn();
      if (!mounted) return;
      if (account == null) {
        setState(() => _busy = false);
        return;
      }
      await state.account.signInWithGoogle(email: account.email, name: account.name, photoUrl: account.photoUrl);
      if (!mounted) return;
      _finish(account.name.split(' ').first);
    } on GoogleAuthException catch (error) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  Future<void> _demo() async {
    final state = RunaScope.of(context);
    final demo = state.content?.demoRegistration;
    await state.account.signIn(code: demo?.code ?? 'RF-DEMO', name: demo?.team);
    final captain = (demo?.members.isNotEmpty ?? false) ? demo!.members.first : null;
    if (state.account.profile == null && captain != null && captain.uid.isNotEmpty) {
      await state.account.saveProfile(
        PlayerProfile(gameId: captain.uid, nickname: captain.name, canton: demo!.canton),
      );
    }
    if (!mounted) return;
    _finish(demo?.team ?? 'jugador');
  }

  Widget _reveal(double start, Widget child) {
    final a = CurvedAnimation(parent: _intro, curve: Interval(start, (start + 0.6).clamp(0, 1), curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(a), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    const text = Color(0xff252525);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          automaticallyImplyLeading: false,
          leading: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Center(
              child: GlassIconButton(
                icon: CupertinoIcons.back,
                tooltip: 'Volver',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
        body: OrbsBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    children: [
                      _reveal(
                        0,
                        Container(
                          width: 104,
                          height: 104,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.7),
                            border: Border.all(color: Colors.white, width: 1.2),
                            boxShadow: [
                              BoxShadow(color: RunaColors.gold.withOpacity(0.35), blurRadius: 30, offset: const Offset(0, 12)),
                            ],
                          ),
                          child: Image.asset(kRunaEmblemLarge, cacheWidth: 300),
                        ),
                      ),
                      const SizedBox(height: 22),
                      _reveal(
                        0.12,
                        Glass(
                          radius: 28,
                          opacity: 0.55,
                          blur: 28,
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Bienvenido',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: text),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Ingresa con tu cuenta de Gmail para seguir tu inscripción, recibir las claves de sala y tu cronograma.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14.5, height: 1.45, color: text.withOpacity(0.62)),
                              ),
                              const SizedBox(height: 26),
                              GradientButton(
                                label: 'Continuar con Google',
                                leading: const GoogleGlyph(size: 30),
                                busy: _busy,
                                onPressed: _google,
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: _error == null
                                    ? const SizedBox(width: double.infinity)
                                    : Padding(
                                        padding: const EdgeInsets.only(top: 14),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: RunaColors.dangerSoft.withOpacity(0.9),
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Icon(CupertinoIcons.exclamationmark_circle, size: 18, color: RunaColors.danger),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _error!,
                                                  style: const TextStyle(fontSize: 13, height: 1.35, color: Color(0xff7a0009)),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Expanded(child: Divider(color: text.withOpacity(0.1))),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: Text('o', style: TextStyle(fontSize: 13, color: text.withOpacity(0.45))),
                                  ),
                                  Expanded(child: Divider(color: text.withOpacity(0.1))),
                                ],
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: _busy ? null : _demo,
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xffd9620f),
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                ),
                                child: const Text('ENTRAR CON LA CUENTA DE PRUEBA'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      _reveal(
                        0.3,
                        Text(
                          'Al continuar aceptas el reglamento de los torneos Runa Fire.\nSolo usamos tu correo para identificar tu inscripción.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, height: 1.45, color: text.withOpacity(0.5)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
