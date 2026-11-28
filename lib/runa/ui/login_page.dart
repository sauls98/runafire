import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../apple_auth.dart';
import '../app_state.dart';
import '../google_auth.dart';
import '../models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'links.dart';
import 'premium.dart';
import 'support_page.dart';
import 'widgets.dart';

/// Inicio de sesión estilo Apple: muro de fotos reales de los eventos en movimiento lento, velo oscuro,
/// titular grande y el botón «Continuar con Google» como píldora blanca.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..forward();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  void _finish(String name, {String? note}) {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    // Tras la transición: si se muestra durante ella, ambas pantallas pintan
    // el mismo SnackBar (Hero duplicado).
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(note == null ? '¡Bienvenido, $name!' : '¡Bienvenido, $name! $note')));
    });
  }

  /// Valida la cuenta de Google en el servidor de Runa Fire y devuelve su token.
  /// Sin validación del servidor no hay sesión: la cuenta debe existir en la API.
  Future<String> _serverToken(AppState state, GoogleAccountInfo account) async {
    final idToken = account.idToken ?? '';
    if (!state.api.enabled || idToken.isEmpty) {
      throw const GoogleAuthException('No pudimos validar tu cuenta de Google. Inténtalo de nuevo.');
    }
    final login = await state.api.loginWithGoogle(idToken, device: 'app-movil');
    if (login.token.isEmpty) {
      throw const GoogleAuthException('No pudimos validar tu cuenta de Google. Inténtalo de nuevo.');
    }
    return login.token;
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
      final token = await _serverToken(state, account);
      await state.account.signInWithGoogle(email: account.email, name: account.name, photoUrl: account.photoUrl, apiToken: token);
      unawaited(state.refreshAccount());
      if (!mounted) return;
      _finish(account.name.split(' ').first);
    } on RunaApiException catch (error) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } on GoogleAuthException catch (error) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  Future<void> _apple() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final state = RunaScope.of(context);
    try {
      final account = await const AppleAuth().signIn();
      if (!mounted) return;
      if (account == null) {
        setState(() => _busy = false);
        return;
      }
      final result = await state.api.loginWithApple(account.identityToken, name: account.name, email: account.email);
      await state.account.signInWithGoogle(email: result.email, name: result.name.isEmpty ? 'Jugador Runa' : result.name, apiToken: result.login.token);
      unawaited(state.refreshAccount());
      if (!mounted) return;
      _finish((result.name.isEmpty ? 'Jugador' : result.name).split(' ').first);
    } on RunaApiException catch (error) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } on AppleAuthException catch (error) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  Widget _reveal(double start, Widget child) {
    final a = CurvedAnimation(parent: _intro, curve: Interval(start, (start + 0.6).clamp(0, 1), curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final photos = state.content?.allPhotos ?? const <Photo>[];
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xff07060a),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Fotos reales de los eventos, en movimiento lento, apenas visibles detrás del vidrio.
            RunaPhotoWall(photos: photos),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.45, 1],
                  colors: [Color(0x6607060a), Color(0x9907060a), Color(0xf207060a)],
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      DarkGlassButton(icon: CupertinoIcons.xmark, tooltip: 'Cerrar', onPressed: () => Navigator.of(context).maybePop()),
                      const Spacer(),
                      DarkGlassButton(
                        icon: CupertinoIcons.question,
                        tooltip: 'Ayuda',
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportPage())),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(14, 0, 14, bottom + 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _reveal(
                    0,
                    ClipRRect(
                      borderRadius: BorderRadius.circular(34),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(34),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Colors.white.withOpacity(0.13), Colors.white.withOpacity(0.05)],
                            ),
                            border: Border.all(color: Colors.white.withOpacity(0.16), width: 0.8),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(19),
                                    color: Colors.black.withOpacity(0.35),
                                    border: Border.all(color: Colors.white.withOpacity(0.14), width: 0.8),
                                    boxShadow: [BoxShadow(color: RunaColors.gold.withOpacity(0.3), blurRadius: 26)],
                                  ),
                                  child: Image.asset(kRunaEmblemLarge, cacheWidth: 200),
                                ),
                              ),
                              const SizedBox(height: 16),
                              _reveal(
                                0.1,
                                const Text(
                                  'Inicia sesión',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontFamily: kDisplayFont, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -1.1, color: Colors.white),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _reveal(
                                0.16,
                                Text(
                                  'Tu escuadra, tus salas y tus resultados de Runa Fire.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 15, height: 1.4, letterSpacing: -0.2, color: Colors.white.withOpacity(0.62)),
                                ),
                              ),
                              const SizedBox(height: 24),
                              if (const AppleAuth().supported) ...[
                                _reveal(0.2, _AppleButton(busy: _busy, onPressed: _apple)),
                                const SizedBox(height: 12),
                              ],
                              _reveal(0.22, _GoogleButton(busy: _busy, onPressed: _google)),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: _error == null
                                    ? const SizedBox(width: double.infinity)
                                    : Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xffff453a).withOpacity(0.16),
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(color: const Color(0xffff453a).withOpacity(0.35), width: 0.8),
                                          ),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Icon(CupertinoIcons.exclamationmark_circle_fill, size: 18, color: Color(0xffff6961)),
                                              const SizedBox(width: 10),
                                              Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13.5, height: 1.35, color: Color(0xffffd2cf)))),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 10),
                              _reveal(
                                0.34,
                                Row(
                                  children: [
                                    Expanded(
                                      child: _GlassButton(
                                        icon: CupertinoIcons.chat_bubble_2,
                                        label: 'Ayuda',
                                        compact: true,
                                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportPage())),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _GlassButton(
                                        icon: CupertinoIcons.doc_text,
                                        label: 'Reglamento',
                                        compact: true,
                                        onPressed: () => openPortalPage('/reglamento'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(CupertinoIcons.lock_fill, size: 12, color: Colors.white.withOpacity(0.4)),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Solo usamos tu correo para identificar tu cuenta.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.42)),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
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

/// Botón de vidrio desenfocado (secundario), como los de Apple sobre fondos con foto.
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.label, required this.onPressed, this.compact = false});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.97,
        onTap: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: compact ? 48 : 54,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withOpacity(0.16), width: 0.8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: compact ? 16 : 18, color: Colors.white.withOpacity(0.9)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: compact ? 14.5 : 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Continuar con Google»: píldora blanca, como «Iniciar sesión con Apple».
/// «Continuar con Apple»: botón negro con el logo de Apple (pauta de Apple), solo en iPhone.
class _AppleButton extends StatelessWidget {
  const _AppleButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Continuar con Apple',
      child: Pressable(
        scale: 0.97,
        onTap: busy
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onPressed();
              },
        child: Container(
          key: const ValueKey('apple-sign-in'),
          height: 58,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withOpacity(0.28), width: 0.8),
          ),
          alignment: Alignment.center,
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Text('', style: TextStyle(color: Colors.white, fontSize: 22, height: 1.1)),
            SizedBox(width: 10),
            Text('Continuar con Apple', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
          ]),
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Continuar con Google',
      child: Pressable(
        scale: 0.97,
        onTap: busy
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onPressed();
              },
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [BoxShadow(color: Colors.white.withOpacity(0.16), blurRadius: 30, offset: const Offset(0, 8))],
          ),
          alignment: Alignment.center,
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xff1c1c1e)))
              : const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GoogleGlyph(size: 26),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Continuar con Google',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: kDisplayFont, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: Color(0xff1c1c1e)),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class DarkGlassButton extends StatelessWidget {
  const DarkGlassButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Pressable(
        scale: 0.9,
        onTap: onPressed,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.14),
                border: Border.all(color: Colors.white.withOpacity(0.18), width: 0.8),
              ),
              child: Icon(icon, size: 18, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tres columnas de fotos que se desplazan lentamente en sentidos alternos. Sin fotos: degradado con el emblema.
class RunaPhotoWall extends StatefulWidget {
  const RunaPhotoWall({super.key, required this.photos});

  final List<Photo> photos;

  @override
  State<RunaPhotoWall> createState() => _RunaPhotoWallState();
}

class _RunaPhotoWallState extends State<RunaPhotoWall> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 70));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Fotos de los eventos primero (no los pósters), hasta 18.
    final photos = widget.photos.where((p) => p.albumId.startsWith('edicion-')).take(18).toList();
    final list = photos.length >= 6 ? photos : widget.photos.take(18).toList();
    if (list.length < 3) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -0.5), radius: 1.1, colors: [Color(0xff3b2a08), Color(0xff07060a)]),
        ),
        child: Align(
          alignment: const Alignment(0, -0.45),
          child: Opacity(opacity: 0.5, child: Image.asset(kRunaEmblemLarge, width: 220)),
        ),
      );
    }
    final columns = [
      for (var c = 0; c < 3; c++) [for (var i = c; i < list.length; i += 3) list[i]]
    ];
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      final width = (box.maxWidth - gap * 4) / 3;
      final tile = width * 1.32;
      return ClipRect(
        child: AnimatedBuilder(
          animation: _drift,
          builder: (context, _) => Stack(
            children: [
              for (var c = 0; c < 3; c++)
                _column(columns[c], left: gap + c * (width + gap), width: width, tile: tile, gap: gap, reverse: c.isOdd),
            ],
          ),
        ),
      );
    });
  }

  Widget _column(List<Photo> items,
      {required double left, required double width, required double tile, required double gap, required bool reverse}) {
    if (items.isEmpty) return const SizedBox.shrink();
    final loop = items.length * (tile + gap);
    final t = reverse ? 1 - _drift.value : _drift.value;
    return Positioned(
      left: left,
      width: width,
      top: -(t * loop) - (reverse ? tile * 0.5 : 0),
      child: Column(
        children: [
          for (final photo in [...items, ...items, ...items])
            Padding(
              padding: EdgeInsets.only(bottom: gap),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image(
                  image: runaImageProvider(photo.thumb, cacheWidth: 420),
                  width: width,
                  height: tile,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => Container(width: width, height: tile, color: const Color(0xff1a1610)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
