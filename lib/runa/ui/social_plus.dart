import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../platform_models.dart';
import '../runa_api.dart';
import '../social_models.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'links.dart';
import 'widgets.dart';

/// Red social v2 y piezas visuales compartidas: imágenes en caché, esqueletos de carga, contadores animados,
/// confeti, pantallas vacías, texto con #etiquetas y @menciones, encuestas, compartir, tendencias y guardados.

String _token(BuildContext context) => RunaScope.of(context).account.session?.apiToken ?? '';

// =====================================================================================================================
// Imágenes en caché (no se vuelven a descargar en cada pantalla)
// =====================================================================================================================

/// Proveedor de imagen de red guardado en caché del teléfono.
ImageProvider runaImage(String url) => CachedNetworkImageProvider(url);

class RunaNetImage extends StatelessWidget {
  const RunaNetImage(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height, this.dark = true, this.error});

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final bool dark;
  final Widget? error;

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        width: width,
        height: height,
        fadeInDuration: const Duration(milliseconds: 220),
        placeholder: (_, __) => Skeleton(width: width, height: height, radius: 0, dark: dark),
        errorWidget: (_, __, ___) => error ?? const Center(child: Icon(CupertinoIcons.photo, color: Colors.white24, size: 36)),
      );
}

// =====================================================================================================================
// Esqueletos de carga (shimmer)
// =====================================================================================================================

class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height, this.radius = 12, this.dark = true, this.circle = false});

  final double? width;
  final double? height;
  final double radius;
  final bool dark;
  final bool circle;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.dark ? const Color(0xff1d1a13) : RunaColors.soft;
    final shine = widget.dark ? const Color(0xff2f2a1e) : RunaColors.lineStrong;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value * 3 - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.circle ? null : BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(t - 1, -0.3),
              end: Alignment(t + 1, 0.3),
              colors: [base, shine, base],
              stops: const [0.25, 0.5, 0.75],
            ),
          ),
        );
      },
    );
  }
}

/// Lista de filas «cargando» (avatar + dos líneas).
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 6, this.dark = true});

  final int rows;
  final bool dark;

  @override
  Widget build(BuildContext context) => ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        itemCount: rows,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(children: [
            Skeleton(width: 42, height: 42, circle: true, dark: dark),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Skeleton(width: 120 + (i % 3) * 30.0, height: 12, dark: dark),
                const SizedBox(height: 8),
                Skeleton(height: 12, dark: dark),
              ]),
            ),
          ]),
        ),
      );
}

/// Publicación a pantalla completa «cargando» (para el inicio tipo TikTok).
class SkeletonSlide extends StatelessWidget {
  const SkeletonSlide({super.key});

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const Skeleton(radius: 0),
        Positioned(
          right: 14,
          bottom: 130,
          child: Column(children: const [
            Skeleton(width: 48, height: 48, circle: true),
            SizedBox(height: 22),
            Skeleton(width: 36, height: 36, circle: true),
            SizedBox(height: 22),
            Skeleton(width: 36, height: 36, circle: true),
          ]),
        ),
        const Positioned(
          left: 14,
          bottom: 120,
          right: 90,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Skeleton(width: 140, height: 16),
            SizedBox(height: 10),
            Skeleton(height: 12),
            SizedBox(height: 6),
            Skeleton(width: 200, height: 12),
          ]),
        ),
      ]);
}

/// Cuadrícula de miniaturas «cargando».
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 9});

  final int count;

  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 0.75,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (var i = 0; i < count; i++) const Skeleton(radius: 0)],
      );
}

// =====================================================================================================================
// Contador animado (XP, diamantes, ranking)
// =====================================================================================================================

class AnimatedCount extends StatefulWidget {
  const AnimatedCount(this.value, {super.key, this.style, this.prefix = '', this.suffix = '', this.duration = const Duration(milliseconds: 900)});

  final int value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;

  @override
  State<AnimatedCount> createState() => _AnimatedCountState();
}

class _AnimatedCountState extends State<AnimatedCount> {
  late int _from = 0;

  @override
  void didUpdateWidget(AnimatedCount old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _from = old.value;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(widget.value),
        tween: Tween(begin: _from.toDouble(), end: widget.value.toDouble()),
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('${widget.prefix}${v.round()}${widget.suffix}', style: widget.style),
      );
}

// =====================================================================================================================
// Resplandor que late (sala abierta, claves listas)
// =====================================================================================================================

class PulseGlow extends StatefulWidget {
  const PulseGlow({super.key, required this.child, this.color = RunaColors.gold, this.radius = 22});

  final Widget child;
  final Color color;
  final double radius;

  @override
  State<PulseGlow> createState() => _PulseGlowState();
}

class _PulseGlowState extends State<PulseGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: [BoxShadow(color: widget.color.withOpacity(0.15 + 0.35 * _c.value), blurRadius: 10 + 18 * _c.value, spreadRadius: 1)],
          ),
          child: child,
        ),
      );
}

// =====================================================================================================================
// «Escribiendo…»: tres puntos que rebotan
// =====================================================================================================================

class TypingDots extends StatefulWidget {
  const TypingDots({super.key, this.color = RunaColors.gold});

  final Color color;

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Transform.translate(
              offset: Offset(0, -3 * math.sin(((_c.value - i * 0.18) % 1) * math.pi).clamp(0, 1)),
              child: Container(width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
            ),
        ]),
      );
}

// =====================================================================================================================
// Celebraciones: confeti
// =====================================================================================================================

/// Lanza confeti dorado sobre toda la pantalla (dura ~2 s) con vibración.
void celebrate(BuildContext context) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  HapticFeedback.mediumImpact();
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Confetti(onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  final _rand = math.Random();
  late final List<_Piece> _pieces = List.generate(90, (_) => _Piece(_rand));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_pieces, _c.value))),
      );
}

class _Piece {
  _Piece(math.Random r)
      : x = r.nextDouble(),
        vx = (r.nextDouble() - 0.5) * 0.5,
        vy = 0.6 + r.nextDouble() * 0.9,
        spin = (r.nextDouble() - 0.5) * 14,
        size = 6 + r.nextDouble() * 7,
        color = const [RunaColors.gold, RunaColors.gold2, Colors.white, Color(0xffff7a00), Color(0xffe53935)][r.nextInt(5)];

  final double x, vx, vy, spin, size;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final y = -0.1 + p.vy * t + 0.4 * t * t;
      final x = p.x + p.vx * t;
      paint.color = p.color.withOpacity((1 - t).clamp(0, 1));
      canvas.save();
      canvas.translate(x * size.width, y * size.height);
      canvas.rotate(p.spin * t);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

// =====================================================================================================================
// Pantallas vacías con personalidad
// =====================================================================================================================

class RunaEmpty extends StatelessWidget {
  const RunaEmpty({super.key, required this.emoji, required this.title, this.message = '', this.action, this.onAction, this.dark = false});

  final String emoji;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final bool dark;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Text(emoji, style: const TextStyle(fontSize: 58)),
            ),
            const SizedBox(height: 10),
            Text(title, textAlign: TextAlign.center, style: TextStyle(color: dark ? Colors.white : RunaColors.text, fontSize: 19, fontWeight: FontWeight.w900)),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center, style: TextStyle(color: dark ? Colors.white70 : RunaColors.muted)),
            ],
            if (action != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ]),
        ),
      );
}

// =====================================================================================================================
// Texto con #etiquetas (se tocan) y @menciones (resaltadas)
// =====================================================================================================================

final _tokenPattern = RegExp(r'([#@])([\p{L}\p{N}_.\-]{2,40})', unicode: true);

/// Apodo como se escribe en una mención («Rey Jaguar» → «@Rey_Jaguar»).
String mentionHandle(String nickname) => '@${nickname.trim().replaceAll(RegExp(r'\s+'), '_')}';

class SocialText extends StatefulWidget {
  const SocialText(this.text, {super.key, this.style, this.maxLines, this.dark = true});

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final bool dark;

  @override
  State<SocialText> createState() => _SocialTextState();
}

class _SocialTextState extends State<SocialText> {
  final List<TapGestureRecognizer> _taps = [];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final base = widget.style ?? TextStyle(color: widget.dark ? Colors.white : RunaColors.text, fontSize: 14.5);
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _tokenPattern.allMatches(widget.text)) {
      // Una «@» o «#» pegada a otra palabra (correo, por ejemplo) no cuenta.
      if (m.start > 0 && RegExp(r'[\p{L}\p{N}_]', unicode: true).hasMatch(widget.text[m.start - 1])) continue;
      if (m.start > last) spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      final word = m.group(0)!;
      if (m.group(1) == '#') {
        final tag = m.group(2)!.toLowerCase();
        final tap = TapGestureRecognizer()..onTap = () => pushPage(context, HashtagPage(tag: tag));
        _taps.add(tap);
        spans.add(TextSpan(text: word, recognizer: tap, style: const TextStyle(color: RunaColors.gold2, fontWeight: FontWeight.w800)));
      } else {
        spans.add(TextSpan(text: word, style: const TextStyle(color: RunaColors.gold2, fontWeight: FontWeight.w800)));
      }
      last = m.end;
    }
    if (last < widget.text.length) spans.add(TextSpan(text: widget.text.substring(last)));
    return Text.rich(TextSpan(style: base, children: spans), maxLines: widget.maxLines, overflow: widget.maxLines == null ? null : TextOverflow.ellipsis);
  }
}

/// Hoja para elegir amigos y etiquetarlos (devuelve las menciones a insertar, p. ej. «@Rey_Jaguar @Lobo»).
Future<String?> pickMentions(BuildContext context) => showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => const _MentionSheet());

class _MentionSheet extends StatefulWidget {
  const _MentionSheet();

  @override
  State<_MentionSheet> createState() => _MentionSheetState();
}

class _MentionSheetState extends State<_MentionSheet> {
  List<FriendCard>? _friends;
  final Set<int> _picked = {};
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    RunaScope.of(context).api.friends(_token(context)).then((v) {
      if (mounted) setState(() => _friends = v.friends);
    }).catchError((Object _) {
      if (mounted) setState(() => _friends = const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
          child: Row(children: [
            const Expanded(child: Text('Etiquetar a tu escuadra', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
            TextButton(
              key: const ValueKey('mention-done'),
              onPressed: _picked.isEmpty
                  ? null
                  : () => Navigator.pop(context, [for (final f in friends ?? const <FriendCard>[]) if (_picked.contains(f.id)) mentionHandle(f.nickname)].join(' ')),
              child: Text(_picked.isEmpty ? 'Listo' : 'Etiquetar ${_picked.length}'),
            ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('Les llegará un aviso. Hasta 5 por publicación.', style: TextStyle(color: RunaColors.muted, fontSize: 12.5)),
        ),
        Expanded(
          child: friends == null
              ? const SkeletonList(rows: 5)
              : friends.isEmpty
                  ? const RunaEmpty(emoji: '🤝', title: 'Aún no tienes amigos', message: 'Agrega jugadores en RUNA MATCH para etiquetarlos.')
                  : ListView(children: [
                      for (final f in friends)
                        CheckboxListTile(
                          value: _picked.contains(f.id),
                          onChanged: (v) => setState(() {
                            if (v == true && _picked.length < 5) {
                              _picked.add(f.id);
                            } else {
                              _picked.remove(f.id);
                            }
                          }),
                          secondary: RunaAvatar(name: f.nickname, photo: f.photo, size: 38),
                          title: Text(f.nickname, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: f.squad.isEmpty ? null : Text(f.squad),
                        ),
                    ]),
        ),
      ]),
    );
  }
}

// =====================================================================================================================
// Encuestas
// =====================================================================================================================

class PollView extends StatefulWidget {
  const PollView({super.key, required this.post, required this.onChanged, this.dark = true});

  final Post post;
  final ValueChanged<Post> onChanged;
  final bool dark;

  @override
  State<PollView> createState() => _PollViewState();
}

class _PollViewState extends State<PollView> {
  bool _busy = false;

  Future<void> _vote(int i) async {
    final post = widget.post;
    final poll = post.poll!;
    if (_busy || poll.myVote == i) return;
    _busy = true;
    HapticFeedback.selectionClick();
    widget.onChanged(post.copyWith(poll: poll.withVote(i)));
    try {
      final fresh = await RunaScope.of(context).api.votePoll(_token(context), post.id, i);
      if (mounted) widget.onChanged(widget.post.copyWith(poll: fresh));
    } on RunaApiException catch (error) {
      if (mounted) {
        widget.onChanged(post);
        showRunaSnack(context, error.message, error: true);
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final poll = widget.post.poll!;
    final fg = widget.dark ? Colors.white : RunaColors.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < poll.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: GestureDetector(
            key: ValueKey('poll-${widget.post.id}-$i'),
            onTap: () => _vote(i),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: widget.dark ? Colors.black38 : RunaColors.soft)),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      widthFactor: poll.voted ? poll.share(i) : 0,
                      heightFactor: 1,
                      child: DecoratedBox(decoration: BoxDecoration(gradient: poll.myVote == i ? RunaColors.goldGradient : null, color: poll.myVote == i ? null : Colors.white24)),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: poll.myVote == i ? RunaColors.gold : Colors.white30)),
                  child: Row(children: [
                    Expanded(
                      child: Text(poll.options[i],
                          style: TextStyle(color: poll.myVote == i ? RunaColors.ink : fg, fontWeight: FontWeight.w800, shadows: poll.myVote == i ? null : const [Shadow(blurRadius: 3)])),
                    ),
                    if (poll.voted) Text('${(poll.share(i) * 100).round()}%', style: TextStyle(color: poll.myVote == i ? RunaColors.ink : fg, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(poll.voted ? '${poll.total} votos · toca otra opción para cambiar' : 'Toca una opción para votar', style: TextStyle(color: fg.withOpacity(0.7), fontSize: 12)),
      ),
    ]);
  }
}

// =====================================================================================================================
// Compartir: por mensaje a un amigo, WhatsApp o copiar
// =====================================================================================================================

String _shareText(Post post) {
  final base = RunaApiConfig.baseUrl.replaceFirst(RegExp(r'/api/app/v1/?$'), '');
  final what = post.isVideo ? 'este clip' : 'esta publicación';
  return 'Mira $what de @${post.author.nickname} en RUNA FIRE 🔥\n$base/app';
}

Future<void> sharePost(BuildContext context, Post post) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (_) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('Compartir', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        ListTile(key: const ValueKey('share-dm'), leading: const Icon(CupertinoIcons.paperplane_fill, color: RunaColors.gold), title: const Text('Enviar a un amigo'), onTap: () => Navigator.pop(context, 'dm')),
        ListTile(leading: const Icon(CupertinoIcons.chat_bubble_text_fill, color: Color(0xff25d366)), title: const Text('WhatsApp'), onTap: () => Navigator.pop(context, 'wa')),
        ListTile(leading: const Icon(CupertinoIcons.doc_on_doc_fill), title: const Text('Copiar texto y enlace'), onTap: () => Navigator.pop(context, 'copy')),
      ]),
    ),
  );
  if (action == null || !context.mounted) return;
  final text = _shareText(post);
  if (action == 'copy') {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showRunaSnack(context, 'Copiado. Pégalo donde quieras.');
  } else if (action == 'wa') {
    final ok = await openPhotoDownload('https://wa.me/?text=${Uri.encodeComponent(text)}');
    if (!ok && context.mounted) showRunaSnack(context, 'No pudimos abrir WhatsApp.', error: true);
  } else {
    final friend = await showModalBottomSheet<FriendCard>(context: context, isScrollControlled: true, builder: (_) => const _FriendPickSheet());
    if (friend == null || !context.mounted) return;
    try {
      await RunaScope.of(context).api.sendDirectMessage(_token(context), friend.id, text);
      if (context.mounted) showRunaSnack(context, 'Enviado a ${friend.nickname}.');
    } on RunaApiException catch (error) {
      if (context.mounted) showRunaSnack(context, error.message, error: true);
    }
  }
}

class _FriendPickSheet extends StatefulWidget {
  const _FriendPickSheet();

  @override
  State<_FriendPickSheet> createState() => _FriendPickSheetState();
}

class _FriendPickSheetState extends State<_FriendPickSheet> {
  List<FriendCard>? _friends;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    RunaScope.of(context).api.friends(_token(context)).then((v) {
      if (mounted) setState(() => _friends = v.friends);
    }).catchError((Object _) {
      if (mounted) setState(() => _friends = const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: Column(children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('¿A quién se lo envías?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        Expanded(
          child: friends == null
              ? const SkeletonList(rows: 5)
              : friends.isEmpty
                  ? const RunaEmpty(emoji: '🤝', title: 'Aún no tienes amigos', message: 'Agrega jugadores en RUNA MATCH para enviarles jugadas.')
                  : ListView(children: [
                      for (final f in friends)
                        ListTile(
                          onTap: () => Navigator.pop(context, f),
                          leading: RunaAvatar(name: f.nickname, photo: f.photo, size: 40),
                          title: Text(f.nickname, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: f.squad.isEmpty ? null : Text(f.squad),
                          trailing: const Icon(CupertinoIcons.paperplane, color: RunaColors.gold),
                        ),
                    ]),
        ),
      ]),
    );
  }
}

// =====================================================================================================================
// Cuadrícula de publicaciones, tendencias, #etiquetas y guardados
// =====================================================================================================================

class PostGrid extends StatelessWidget {
  const PostGrid({super.key, required this.posts, this.shrinkWrap = false});

  final List<Post> posts;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) => GridView.builder(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.75),
        itemCount: posts.length,
        itemBuilder: (context, i) {
          final p = posts[i];
          final image = p.thumb ?? p.photo;
          return GestureDetector(
            key: ValueKey('grid-post-${p.id}'),
            onTap: () => pushPage(context, PostViewerPage(posts: posts, initial: i)),
            child: Stack(fit: StackFit.expand, children: [
              if (image != null)
                Hero(tag: 'post-${p.id}', child: RunaNetImage(image))
              else
                Container(
                  color: RunaColors.goldSoft,
                  padding: const EdgeInsets.all(8),
                  alignment: Alignment.center,
                  child: Text(p.text, maxLines: 5, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              if (p.isVideo) const Positioned(right: 6, top: 6, child: Icon(CupertinoIcons.play_fill, color: Colors.white, size: 16, shadows: [Shadow(blurRadius: 4)])),
              if (p.poll != null) const Positioned(left: 6, top: 6, child: Text('📊', style: TextStyle(fontSize: 14))),
              Positioned(
                left: 6,
                bottom: 4,
                child: Text('🔥 ${p.likes}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 4)])),
              ),
            ]),
          );
        },
      );
}

/// «Tendencias de la semana»: #etiquetas más usadas y lo más visto.
class TrendingPage extends StatefulWidget {
  const TrendingPage({super.key});

  @override
  State<TrendingPage> createState() => _TrendingPageState();
}

class _TrendingPageState extends State<TrendingPage> {
  Trending? _data;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await RunaScope.of(context).api.trending(_token(context));
      if (mounted) setState(() => _data = data);
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔥 Tendencias'),
        actions: [
          IconButton(tooltip: 'Guardados', icon: const Icon(CupertinoIcons.bookmark_fill, color: RunaColors.gold), onPressed: () => pushPage(context, const SavedPostsPage())),
        ],
      ),
      body: _error != null
          ? RunaEmpty(emoji: '📡', title: 'Sin conexión', message: _error!, action: 'Reintentar', onAction: () {
              setState(() => _error = null);
              _load();
            })
          : data == null
              ? const SkeletonGrid(count: 12)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(children: [
                    if (data.tags.isNotEmpty) ...[
                      const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 6), child: Text('Etiquetas de la semana', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final (tag, total) in data.tags)
                            ActionChip(
                              key: ValueKey('tag-$tag'),
                              avatar: const Text('#', style: TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900)),
                              label: Text('$tag · $total'),
                              onPressed: () => pushPage(context, HashtagPage(tag: tag)),
                            ),
                        ]),
                      ),
                    ],
                    const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 8), child: Text('Top de la semana', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                    if (data.posts.isEmpty)
                      const RunaEmpty(emoji: '🏆', title: 'Aún no hay top', message: 'Publica tu mejor jugada con #booyah o #headshot.')
                    else
                      PostGrid(posts: data.posts, shrinkWrap: true),
                  ]),
                ),
    );
  }
}

class HashtagPage extends StatefulWidget {
  const HashtagPage({super.key, required this.tag});

  final String tag;

  @override
  State<HashtagPage> createState() => _HashtagPageState();
}

class _HashtagPageState extends State<HashtagPage> {
  List<Post>? _posts;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    RunaScope.of(context).api.hashtagPosts(_token(context), widget.tag).then((v) {
      if (mounted) setState(() => _posts = v);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e is RunaApiException ? e.message : 'No pudimos cargar.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final posts = _posts;
    return Scaffold(
      appBar: AppBar(title: Text('#${widget.tag}')),
      body: _error != null
          ? RunaEmpty(emoji: '📡', title: 'No pudimos cargar', message: _error!)
          : posts == null
              ? const SkeletonGrid(count: 12)
              : posts.isEmpty
                  ? RunaEmpty(emoji: '#️⃣', title: 'Nada con #${widget.tag}', message: 'Sé el primero en usar esta etiqueta.')
                  : PostGrid(posts: posts),
    );
  }
}

class SavedPostsPage extends StatefulWidget {
  const SavedPostsPage({super.key});

  @override
  State<SavedPostsPage> createState() => _SavedPostsPageState();
}

class _SavedPostsPageState extends State<SavedPostsPage> {
  List<Post>? _posts;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    RunaScope.of(context).api.savedPosts(_token(context)).then((v) {
      if (mounted) setState(() => _posts = v);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e is RunaApiException ? e.message : 'No pudimos cargar.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final posts = _posts;
    return Scaffold(
      appBar: AppBar(title: const Text('🔖 Guardados')),
      body: _error != null
          ? RunaEmpty(emoji: '📡', title: 'No pudimos cargar', message: _error!)
          : posts == null
              ? const SkeletonGrid(count: 12)
              : posts.isEmpty
                  ? const RunaEmpty(emoji: '🔖', title: 'Nada guardado', message: 'Toca el marcador en un clip o foto para guardarlo aquí. Solo tú lo ves.')
                  : PostGrid(posts: posts),
    );
  }
}
