import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../app_state.dart';
import '../platform_models.dart';
import '../runa_api.dart';
import '../social_models.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'friends_page.dart';
import 'groups_page.dart';
import 'links.dart';
import 'login_page.dart';
import 'modules.dart';
import 'platform_pages.dart';
import 'player_photo.dart';
import 'social_plus.dart';
import 'widgets.dart';

/// Inicio tipo TikTok, retos, bandeja de chats, historias (vistas, reacciones, respuestas y música), recorte de fotos,
/// zoom y «quién reaccionó». Todo conectado al servidor (`/api/app/v1`).

String _token(BuildContext context) => RunaScope.of(context).account.session?.apiToken ?? '';

String agoLabel(DateTime? date) {
  if (date == null) return '';
  final d = DateTime.now().difference(date);
  if (d.inMinutes < 1) return 'ahora';
  if (d.inHours < 1) return 'hace ${d.inMinutes} min';
  if (d.inDays < 1) return 'hace ${d.inHours} h';
  if (d.inDays < 7) return 'hace ${d.inDays} d';
  return '${date.day}/${date.month}/${date.year}';
}

class RunaAvatar extends StatelessWidget {
  const RunaAvatar({super.key, required this.name, this.photo, this.size = 40, this.ring = false, this.onTap});

  final String name;
  final String? photo;
  final double size;
  final bool ring;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(
      radius: size / 2,
      backgroundColor: RunaColors.gold,
      backgroundImage: photo != null ? CachedNetworkImageProvider(photo!) : null,
      child: photo == null ? Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(), style: TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w800, fontSize: size * 0.4)) : null,
    );
    final child = ring
        ? Container(padding: const EdgeInsets.all(2.5), decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RunaColors.goldGradient), child: avatar)
        : avatar;
    return onTap == null ? child : GestureDetector(onTap: onTap, child: child);
  }
}

void openProfile(BuildContext context, FriendCard card) => pushPage(context, PlayerProfilePage(playerId: card.id));

// =====================================================================================================================
// Zoom de fotos
// =====================================================================================================================

class ZoomImagePage extends StatelessWidget {
  const ZoomImagePage({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
        body: Center(
          child: InteractiveViewer(minScale: 1, maxScale: 5, child: Image(image: CachedNetworkImageProvider(url), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(CupertinoIcons.photo, color: Colors.white38, size: 60))),
        ),
      );
}

// =====================================================================================================================
// Recortar foto antes de subir
// =====================================================================================================================

/// Elige una foto y deja recortarla («cuadrarla»). [aspectRatio] null = libre con opciones 1:1, 4:5 y 16:9.
Future<Uint8List?> pickAndCropImage(BuildContext context, {required String title, double? aspectRatio, bool circle = false}) async {
  final picked = await pickRunaImage(context, title: title);
  if (picked == null || !context.mounted) return null;
  return Navigator.of(context).push<Uint8List>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => CropPage(bytes: picked.bytes, aspectRatio: aspectRatio, circle: circle)));
}

class CropPage extends StatefulWidget {
  const CropPage({super.key, required this.bytes, this.aspectRatio, this.circle = false});

  final Uint8List bytes;
  final double? aspectRatio;
  final bool circle;

  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  final _controller = CropController();
  late double? _ratio = widget.aspectRatio ?? 1;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Ajusta tu foto'),
        actions: [
          TextButton(
            key: const ValueKey('crop-done'),
            onPressed: _busy
                ? null
                : () {
                    setState(() => _busy = true);
                    widget.circle ? _controller.cropCircle() : _controller.crop();
                    // Si el recorte falla (selección inválida) onCropped no se dispara: liberamos el botón para reintentar.
                    Future.delayed(const Duration(seconds: 6), () {
                      if (mounted && _busy) {
                        setState(() => _busy = false);
                        showRunaSnack(context, 'No se pudo recortar la foto. Ajusta la selección e inténtalo de nuevo.', error: true);
                      }
                    });
                  },
            child: const Text('Listo', style: TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Crop(
            image: widget.bytes,
            controller: _controller,
            aspectRatio: _ratio,
            withCircleUi: widget.circle,
            interactive: true,
            baseColor: Colors.black,
            maskColor: Colors.black.withOpacity(0.6),
            onCropped: (bytes) {
              if (mounted) Navigator.of(context).pop(bytes);
            },
          ),
        ),
        if (widget.aspectRatio == null && !widget.circle)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final (label, ratio) in const [('1:1', 1.0), ('4:5', 0.8), ('16:9', 16 / 9)])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _ratio == ratio,
                      onSelected: (_) {
                        setState(() => _ratio = ratio);
                        _controller.aspectRatio = ratio;
                      },
                    ),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}

// =====================================================================================================================
// Quién reaccionó
// =====================================================================================================================

Future<void> showReactionsWho(BuildContext context, Future<List<ReactionEntry>> Function() load, {String title = 'Reacciones'}) =>
    showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => _WhoSheet(load: load, title: title));

class _WhoSheet extends StatefulWidget {
  const _WhoSheet({required this.load, required this.title});

  final Future<List<ReactionEntry>> Function() load;
  final String title;

  @override
  State<_WhoSheet> createState() => _WhoSheetState();
}

class _WhoSheetState extends State<_WhoSheet> {
  List<ReactionEntry>? _items;
  String? _filter;

  @override
  void initState() {
    super.initState();
    widget.load().then((v) {
      if (mounted) setState(() => _items = v);
    }).catchError((Object _) {
      if (mounted) setState(() => _items = const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final types = {for (final i in items ?? const <ReactionEntry>[]) if (i.type != null) i.type!};
    final shown = (items ?? const <ReactionEntry>[]).where((i) => _filter == null || i.type == _filter).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Column(children: [
        Padding(padding: const EdgeInsets.all(14), child: Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        if (types.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              ChoiceChip(label: Text('Todas ${items!.length}'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
              for (final t in types)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(label: Text('${reactionEmoji(t)} ${items.where((i) => i.type == t).length}'), selected: _filter == t, onSelected: (_) => setState(() => _filter = t)),
                ),
            ]),
          ),
        Expanded(
          child: items == null
              ? const Center(child: CircularProgressIndicator())
              : shown.isEmpty
                  ? const Center(child: Text('Aún nadie.'))
                  : ListView(children: [
                      for (final i in shown)
                        ListTile(
                          onTap: () => openProfile(context, i.card),
                          leading: RunaAvatar(name: i.card.nickname, photo: i.card.photo),
                          title: Text(i.card.nickname, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: i.card.squad.isEmpty ? null : Text(i.card.squad),
                          trailing: i.type == null ? null : Text(_emojiAny(i.type!), style: const TextStyle(fontSize: 24)),
                        ),
                    ]),
        ),
      ]),
    );
  }

  /// Emojis de publicaciones y de la galería oficial.
  static String _emojiAny(String type) => const {
        'fuego': '🔥', 'risa': '😂', 'wow': '😮', 'rey': '👑', 'love': '❤️', 'fire': '🔥', 'haha': '😂', 'clap': '👏', 'trophy': '🏆',
      }[type] ?? type;
}

// =====================================================================================================================
// Comentarios
// =====================================================================================================================

/// Cuadro para editar un texto (comentario o publicación). Devuelve el texto nuevo o null si se cancela.
Future<String?> editTextDialog(BuildContext context, {required String title, required String initial, int maxLength = 500}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: TextField(key: const ValueKey('edit-text-input'), controller: controller, autofocus: true, minLines: 1, maxLines: 6, maxLength: maxLength),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancelar')),
        FilledButton(key: const ValueKey('edit-text-save'), onPressed: () => Navigator.pop(dialog, controller.text.trim()), child: const Text('Guardar')),
      ],
    ),
  );
  controller.dispose();
  return result;
}

/// Confirmación simple antes de borrar.
Future<bool> confirmAction(BuildContext context, {required String title, required String message, required String confirm}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancelar')),
          FilledButton(key: const ValueKey('confirm-action'), style: FilledButton.styleFrom(backgroundColor: RunaColors.danger), onPressed: () => Navigator.pop(dialog, true), child: Text(confirm)),
        ],
      ),
    ) ??
    false;

class CommentsSheet extends StatefulWidget {
  const CommentsSheet({super.key, required this.post});

  final Post post;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  List<PostComment>? _items;
  bool _started = false;
  PostComment? _replyTo;
  bool _sending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    RunaScope.of(context).api.postComments(_token(context), widget.post.id).then((v) {
      if (mounted) setState(() => _items = v);
    }).catchError((Object _) {
      if (mounted) setState(() => _items = const []);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    _sending = true;
    try {
      final c = await RunaScope.of(context).api.commentPost(_token(context), widget.post.id, text, replyTo: _replyTo?.id);
      _input.clear();
      HapticFeedback.lightImpact();
      if (mounted) {
        setState(() {
          _items = [...?_items, c];
          _replyTo = null;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      _sending = false;
    }
  }

  void _reply(PostComment c) {
    final handle = mentionHandle(c.author.nickname);
    setState(() => _replyTo = c);
    if (!_input.text.contains(handle)) _input.text = '$handle ${_input.text}';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
    _focus.requestFocus();
  }

  Future<void> _like(PostComment c) async {
    HapticFeedback.selectionClick();
    void put(PostComment v) => setState(() => _items = [for (final x in _items ?? const <PostComment>[]) x.id == v.id ? v : x]);
    put(c.copyWith(liked: !c.liked, likes: c.likes + (c.liked ? -1 : 1)));
    try {
      final (liked, total) = await RunaScope.of(context).api.likeComment(_token(context), c.id);
      if (mounted) put(c.copyWith(liked: liked, likes: total));
    } on RunaApiException catch (error) {
      if (mounted) {
        put(c);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  Future<void> _mention() async {
    final tags = await pickMentions(context);
    if (tags == null || !mounted) return;
    final sep = _input.text.isEmpty || _input.text.endsWith(' ') ? '' : ' ';
    _input.text = '${_input.text}$sep$tags ';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
    _focus.requestFocus();
  }

  /// Mis comentarios: editar o borrar. En mi publicación también puedo borrar los de otros.
  Future<void> _options(PostComment c) async {
    if (!c.mine && !widget.post.mine) return;
    HapticFeedback.selectionClick();
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (c.mine)
            ListTile(key: const ValueKey('comment-edit'), leading: const Icon(CupertinoIcons.pencil), title: const Text('Editar comentario'), onTap: () => Navigator.pop(sheet, 'edit')),
          ListTile(
            key: const ValueKey('comment-delete'),
            leading: const Icon(CupertinoIcons.trash, color: RunaColors.danger),
            title: const Text('Eliminar comentario', style: TextStyle(color: RunaColors.danger)),
            onTap: () => Navigator.pop(sheet, 'delete'),
          ),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    final api = RunaScope.of(context).api;
    final token = _token(context);
    try {
      if (action == 'edit') {
        final text = await editTextDialog(context, title: 'Editar comentario', initial: c.text, maxLength: 500);
        if (text == null || text.isEmpty || text == c.text || !mounted) return;
        final saved = await api.editComment(token, c.id, text);
        final value = saved.text.isEmpty ? text : saved.text;
        if (mounted) setState(() => _items = [for (final x in _items ?? const <PostComment>[]) x.id == c.id ? c.copyWith(text: value) : x]);
      } else {
        if (!await confirmAction(context, title: '¿Eliminar comentario?', message: 'Se borra también con sus respuestas.', confirm: 'Eliminar') || !mounted) return;
        await api.deleteComment(token, c.id);
        if (mounted) setState(() => _items = [for (final x in _items ?? const <PostComment>[]) if (x.id != c.id && x.replyTo != c.id) x]);
      }
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Widget _comment(PostComment c) {
    final reply = c.replyTo != null;
    final canManage = c.mine || widget.post.mine;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: canManage ? () => _options(c) : null,
      child: Padding(
      key: ValueKey('comment-${c.id}'),
      padding: EdgeInsets.fromLTRB(reply ? 58 : 14, 8, 6, 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RunaAvatar(name: c.author.nickname, photo: c.author.photo, size: reply ? 28 : 36, onTap: () => openProfile(context, c.author)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: c.author.nickname, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
              TextSpan(text: '  ${agoLabel(c.date)}', style: const TextStyle(fontSize: 11, color: RunaColors.muted)),
            ])),
            const SizedBox(height: 2),
            SocialText(c.text, dark: false, style: const TextStyle(color: RunaColors.text, fontSize: 15)),
            Row(children: [
              GestureDetector(
                key: ValueKey('reply-${c.id}'),
                onTap: () => _reply(c),
                child: const Padding(padding: EdgeInsets.only(top: 4), child: Text('Responder', style: TextStyle(color: RunaColors.muted, fontWeight: FontWeight.w700, fontSize: 12.5))),
              ),
              if (canManage) ...[
                const SizedBox(width: 16),
                GestureDetector(
                  key: ValueKey('comment-options-${c.id}'),
                  onTap: () => _options(c),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(c.mine ? 'Editar · Eliminar' : 'Eliminar', style: const TextStyle(color: RunaColors.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                ),
              ],
            ]),
          ]),
        ),
        GestureDetector(
          key: ValueKey('like-comment-${c.id}'),
          onTap: () => _like(c),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Column(children: [
              AnimatedScale(
                scale: c.liked ? 1.2 : 1,
                duration: const Duration(milliseconds: 160),
                child: Icon(c.liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart, size: 18, color: c.liked ? RunaColors.danger : RunaColors.muted),
              ),
              if (c.likes > 0) Text('${c.likes}', style: const TextStyle(fontSize: 11, color: RunaColors.muted)),
            ]),
          ),
        ),
      ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) Navigator.pop(context, items?.length ?? widget.post.comments);
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(children: [
            Padding(padding: const EdgeInsets.all(14), child: Text('${items?.length ?? widget.post.comments} comentarios', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
            Expanded(
              child: items == null
                  ? const SkeletonList(rows: 5, dark: false)
                  : items.isEmpty
                      ? const RunaEmpty(emoji: '💬', title: 'Sé el primero en comentar', message: 'Etiqueta a tu escuadra con @ para que lo vean.')
                      : ListView(children: [for (final c in threadComments(items)) _comment(c)]),
            ),
            if (_replyTo != null)
              Container(
                color: RunaColors.soft,
                padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                child: Row(children: [
                  Expanded(child: Text('Respondiendo a ${_replyTo!.author.nickname}', style: const TextStyle(color: RunaColors.muted, fontSize: 12.5))),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(CupertinoIcons.xmark, size: 16), onPressed: () => setState(() => _replyTo = null)),
                ]),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 8, 8),
                child: Row(children: [
                  IconButton(key: const ValueKey('comment-mention'), tooltip: 'Etiquetar', icon: const Icon(CupertinoIcons.at, color: RunaColors.goldText), onPressed: _mention),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('comment-input'),
                      controller: _input,
                      focusNode: _focus,
                      maxLength: 500,
                      decoration: InputDecoration(hintText: _replyTo == null ? 'Agrega un comentario…' : 'Tu respuesta…', counterText: ''),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(icon: const Icon(CupertinoIcons.paperplane_fill, color: RunaColors.goldText), onPressed: _send),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// =====================================================================================================================
// Inicio tipo TikTok: «Para ti» / «Amigos»
// =====================================================================================================================

class ForYouPage extends StatefulWidget {
  const ForYouPage({super.key});

  @override
  State<ForYouPage> createState() => _ForYouPageState();
}

class _ForYouPageState extends State<ForYouPage> {
  bool _friends = false;
  final List<Post> _posts = [];
  int _page = 1;
  bool _more = true;
  bool _loading = false;
  String? _error;
  int _index = 0;
  bool _started = false;
  final _pager = PageController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reload();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _posts.clear();
      _page = 1;
      _more = true;
      _index = 0;
      _error = null;
    });
    if (_pager.hasClients) _pager.jumpToPage(0);
    await _loadMore();
  }

  Future<void> _loadMore() async {
    final token = _token(context);
    if (_loading || !_more || token.isEmpty) return;
    _loading = true;
    try {
      final items = await RunaScope.of(context).api.feed(token, friends: _friends, page: _page);
      if (!mounted) return;
      setState(() {
        final ids = {for (final p in _posts) p.id};
        _posts.addAll(items.where((p) => !ids.contains(p.id)));
        _page++;
        _more = items.length >= 15;
        _error = null;
      });
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      _loading = false;
    }
  }

  Future<void> _create() async {
    final done = await openComposer(context);
    if (done == true) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _token(context).isNotEmpty;
    final visible = TickerMode.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          if (!signedIn)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(CupertinoIcons.play_rectangle_fill, color: RunaColors.gold, size: 60),
                  const SizedBox(height: 12),
                  const Text('Clips y fotos de la comunidad', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  const Text('Ingresa con Gmail para ver, reaccionar y subir tus jugadas.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: () => pushPage(context, const LoginPage()), child: const Text('Ingresar')),
                ]),
              ),
            )
          else if (_posts.isEmpty)
            Center(
              child: _error != null
                  ? RunaEmpty(emoji: '📡', title: 'Sin conexión', message: _error!, action: 'Reintentar', onAction: _reload, dark: true)
                  : _more
                      ? const SkeletonSlide()
                      : RunaEmpty(
                          emoji: '🔥',
                          title: _friends ? 'Tus amigos aún no publican' : 'Sé el primero en publicar',
                          message: 'Sube tu booyah, tu mejor kill o una foto con tu escuadra.',
                          action: 'Subir clip o foto',
                          onAction: _create,
                          dark: true,
                        ),
            )
          else
            RefreshIndicator(
              onRefresh: _reload,
              child: PageView.builder(
                key: const ValueKey('for-you-pager'),
                controller: _pager,
                scrollDirection: Axis.vertical,
                itemCount: _posts.length,
                onPageChanged: (i) {
                  setState(() => _index = i);
                  if (i >= _posts.length - 3) _loadMore();
                },
                itemBuilder: (context, i) => PostSlide(
                  key: ValueKey('slide-${_posts[i].id}'),
                  post: _posts[i],
                  active: visible && i == _index,
                  preload: (i - _index).abs() <= 1,
                  onChanged: (p) => setState(() => _posts[i] = p),
                  onDeleted: () => setState(() => _posts.removeAt(i)),
                ),
              ),
            ),
          // Barra superior: secciones de Comunidad + «Amigos | Para ti» + subir.
          SafeArea(
            child: Column(children: [
              const CommunitySections(dark: true),
              Row(children: [
                const SizedBox(width: 8),
                IconButton(
                  key: const ValueKey('open-trending'),
                  tooltip: 'Tendencias y #etiquetas',
                  onPressed: signedIn ? () => pushPage(context, const TrendingPage()) : null,
                  icon: const Icon(CupertinoIcons.flame, color: Colors.white, size: 26, shadows: [Shadow(blurRadius: 6)]),
                ),
                Expanded(
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _tab('Amigos', _friends, () {
                      if (_friends) return;
                      _friends = true;
                      _reload();
                    }),
                    Container(width: 1, height: 14, color: Colors.white38, margin: const EdgeInsets.symmetric(horizontal: 12)),
                    _tab('Para ti', !_friends, () {
                      if (!_friends) return;
                      _friends = false;
                      _reload();
                    }),
                  ]),
                ),
                IconButton(
                  key: const ValueKey('create-post'),
                  tooltip: 'Subir clip o foto',
                  onPressed: signedIn ? _create : null,
                  icon: const Icon(CupertinoIcons.add_circled_solid, color: RunaColors.gold, size: 30),
                ),
                const SizedBox(width: 8),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _tab(String label, bool selected, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white60,
            fontSize: 17,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
            shadows: const [Shadow(blurRadius: 6)],
          ),
        ),
      );
}

/// Vista a pantalla completa de una lista de publicaciones (desde el perfil o un reto).
class PostViewerPage extends StatefulWidget {
  const PostViewerPage({super.key, required this.posts, this.initial = 0});

  final List<Post> posts;
  final int initial;

  @override
  State<PostViewerPage> createState() => _PostViewerPageState();
}

class _PostViewerPageState extends State<PostViewerPage> {
  late final List<Post> _posts = [...widget.posts];
  late int _index = widget.initial;
  late final _pager = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        appBar: AppBar(backgroundColor: Colors.transparent, foregroundColor: Colors.white, elevation: 0),
        body: PageView.builder(
          controller: _pager,
          scrollDirection: Axis.vertical,
          itemCount: _posts.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => PostSlide(
            post: _posts[i],
            active: i == _index,
            preload: (i - _index).abs() <= 1,
            bottomPadding: 24,
            onChanged: (p) => setState(() => _posts[i] = p),
            onDeleted: () => Navigator.of(context).pop(),
          ),
        ),
      );
}

/// Una publicación a pantalla completa: clip (reproduce solo, en bucle, tocar pausa) o foto con zoom; a la derecha
/// perfil, reacciones (tocar = 🔥, mantener = elegir), comentarios y reto.
class PostSlide extends StatefulWidget {
  const PostSlide({super.key, required this.post, required this.active, this.preload = true, required this.onChanged, required this.onDeleted, this.bottomPadding = 110});

  final Post post;
  final bool active;
  final bool preload;
  final ValueChanged<Post> onChanged;
  final VoidCallback onDeleted;
  final double bottomPadding;

  @override
  State<PostSlide> createState() => _PostSlideState();
}

class _PostSlideState extends State<PostSlide> {
  VideoPlayerController? _video;
  bool _paused = false;
  bool _burst = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PostSlide old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final url = widget.post.video;
    if (url == null) return;
    if (widget.preload && _video == null) {
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      _video = c;
      c.initialize().then((_) {
        if (!mounted) return;
        c.setLooping(true);
        if (widget.active && !_paused) c.play();
        setState(() {});
      }).catchError((Object _) {});
    } else if (!widget.preload && _video != null) {
      _video!.dispose();
      _video = null;
    }
    final c = _video;
    if (c != null && c.value.isInitialized) {
      if (widget.active && !_paused) {
        c.play();
      } else {
        c.pause();
      }
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  Future<void> _react(String type) async {
    final post = widget.post;
    final removing = post.myReaction == type;
    HapticFeedback.lightImpact();
    widget.onChanged(removing ? post.copyWith(clearReaction: true, likes: post.likes - 1) : post.copyWith(myReaction: type, likes: post.likes + (post.liked ? 0 : 1)));
    try {
      final (mine, total, counts) = await RunaScope.of(context).api.reactPost(_token(context), post.id, type: type);
      if (mounted) widget.onChanged(widget.post.copyWith(myReaction: mine, clearReaction: mine == null, likes: total, reactions: counts));
    } on RunaApiException catch (error) {
      if (mounted) {
        widget.onChanged(post);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  Future<void> _toggleSave() async {
    final post = widget.post;
    HapticFeedback.selectionClick();
    widget.onChanged(post.copyWith(saved: !post.saved));
    try {
      final saved = await RunaScope.of(context).api.toggleSavePost(_token(context), post.id);
      if (!mounted) return;
      widget.onChanged(widget.post.copyWith(saved: saved));
      showRunaSnack(context, saved ? 'Guardada en tu colección 🔖' : 'Quitada de guardados.');
    } on RunaApiException catch (error) {
      if (mounted) {
        widget.onChanged(post);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  void _doubleTap() {
    setState(() => _burst = true);
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _burst = false);
    });
    if (!widget.post.liked) _react('fuego');
  }

  Future<void> _pickReaction() async {
    final type = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final (key, emoji) in kPostReactions)
              GestureDetector(onTap: () => Navigator.pop(context, key), child: Text(emoji, style: const TextStyle(fontSize: 40))),
          ]),
        ),
      ),
    );
    if (type != null) await _react(type);
  }

  Future<void> _comments() async {
    _video?.pause();
    final count = await showModalBottomSheet<int>(context: context, isScrollControlled: true, builder: (_) => CommentsSheet(post: widget.post));
    if (count != null && mounted) widget.onChanged(widget.post.copyWith(comments: count));
    if (widget.active && !_paused) _video?.play();
  }

  Future<void> _menu() async {
    final post = widget.post;
    final api = RunaScope.of(context).api;
    final token = _token(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(CupertinoIcons.person_2_fill), title: const Text('Ver quién reaccionó'), onTap: () => Navigator.pop(context, 'who')),
          if (post.mine && post.poll == null) ListTile(key: const ValueKey('post-edit'), leading: const Icon(CupertinoIcons.pencil), title: const Text('Editar texto'), onTap: () => Navigator.pop(context, 'edit')),
          if (post.mine) ListTile(leading: const Icon(CupertinoIcons.trash, color: RunaColors.danger), title: const Text('Borrar publicación'), onTap: () => Navigator.pop(context, 'delete')),
          if (!post.mine) ListTile(leading: const Icon(CupertinoIcons.flag_fill, color: RunaColors.danger), title: const Text('Reportar'), onTap: () => Navigator.pop(context, 'report')),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    try {
      if (action == 'who') {
        await showReactionsWho(context, () => api.postReactions(_token(context), post.id));
      } else if (action == 'edit') {
        final text = await editTextDialog(context, title: 'Editar publicación', initial: post.text, maxLength: 1000);
        if (text == null || text == post.text || !mounted) return;
        await api.editPost(token, post.id, text);
        widget.onChanged(post.copyWith(text: text));
        if (mounted) showRunaSnack(context, 'Publicación actualizada');
      } else if (action == 'delete') {
        if (!await confirmAction(context, title: '¿Borrar publicación?', message: 'No se puede deshacer.', confirm: 'Borrar') || !mounted) return;
        await api.deletePost(token, post.id);
        widget.onDeleted();
      } else {
        final msg = await api.reportPost(_token(context), post.id);
        if (mounted) showRunaSnack(context, msg);
      }
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final video = _video;
    final Widget media;
    if (post.isVideo && video != null && video.value.isInitialized) {
      media = FittedBox(fit: BoxFit.contain, child: SizedBox(width: video.value.size.width, height: video.value.size.height, child: VideoPlayer(video)));
    } else if (post.isVideo) {
      media = Stack(fit: StackFit.expand, children: [
        if (post.thumb != null)
          Hero(tag: 'post-${post.id}', child: Image(image: CachedNetworkImageProvider(post.thumb!), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
        Center(child: post.processing ? const Text('🎬 Procesando tu clip…', style: TextStyle(color: Colors.white70)) : const CircularProgressIndicator(color: RunaColors.gold)),
      ]);
    } else if (post.photo != null) {
      media = InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        child: Hero(tag: 'post-${post.id}', child: Image(image: CachedNetworkImageProvider(post.photo!), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
      );
    } else {
      media = Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff2a2110), RunaColors.ink])),
        alignment: Alignment.center,
        padding: EdgeInsets.fromLTRB(32, 32, 32, post.poll != null ? 260 : 32),
        child: SocialText(post.text, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.3)),
      );
    }

    return GestureDetector(
      onTap: post.isVideo
          ? () {
              setState(() => _paused = !_paused);
              _sync();
            }
          : null,
      onDoubleTap: _doubleTap,
      child: Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Colors.black),
        media,
        if (post.isVideo && _paused) const Center(child: Icon(CupertinoIcons.play_fill, color: Colors.white70, size: 72)),
        if (_burst)
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.2, end: 1),
              duration: const Duration(milliseconds: 550),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: Opacity(opacity: s.clamp(0, 1), child: child)),
              child: const Text('🔥', style: TextStyle(fontSize: 120, shadows: [Shadow(blurRadius: 24, color: Color(0xaaff7a00))])),
            ),
          ),
        // Sombra inferior para leer el texto.
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 280,
          child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xcc000000)]))),
        ),
        // Acciones a la derecha.
        Positioned(
          right: 10,
          bottom: widget.bottomPadding + 10,
          child: Column(children: [
            RunaAvatar(name: post.author.nickname, photo: post.author.photo, size: 48, ring: true, onTap: () => openProfile(context, post.author)),
            const SizedBox(height: 18),
            GestureDetector(
              key: ValueKey('react-${post.id}'),
              onTap: () => _react(post.myReaction ?? 'fuego'),
              onLongPress: _pickReaction,
              child: Text(post.liked ? reactionEmoji(post.myReaction) : '🤍', style: const TextStyle(fontSize: 34)),
            ),
            GestureDetector(
              onTap: () => showReactionsWho(context, () => RunaScope.of(context).api.postReactions(_token(context), post.id)),
              child: Text('${post.likes}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 4)])),
            ),
            const SizedBox(height: 14),
            IconButton(onPressed: _comments, icon: const Icon(CupertinoIcons.chat_bubble_fill, color: Colors.white, size: 32)),
            Text('${post.comments}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 4)])),
            const SizedBox(height: 10),
            IconButton(
              key: ValueKey('save-${post.id}'),
              tooltip: post.saved ? 'Quitar de guardados' : 'Guardar',
              onPressed: _toggleSave,
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                child: Icon(post.saved ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, key: ValueKey(post.saved), color: post.saved ? RunaColors.gold : Colors.white, size: 28),
              ),
            ),
            IconButton(
              key: ValueKey('share-${post.id}'),
              tooltip: 'Compartir',
              onPressed: () => sharePost(context, post),
              icon: const Icon(CupertinoIcons.arrowshape_turn_up_right_fill, color: Colors.white, size: 28),
            ),
            IconButton(onPressed: _menu, icon: const Icon(CupertinoIcons.ellipsis, color: Colors.white, size: 28)),
          ]),
        ),
        // Autor, texto y reto.
        Positioned(
          left: 14,
          right: 80,
          bottom: widget.bottomPadding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (post.challengeTitle.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(gradient: RunaColors.goldGradient, borderRadius: BorderRadius.circular(20)),
                child: Text('🏆 ${post.challengeTitle}', style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            GestureDetector(
              onTap: () => openProfile(context, post.author),
              child: Row(children: [
                Flexible(child: Text('@${post.author.nickname}', overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w900))),
                if (post.author.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(CupertinoIcons.checkmark_seal_fill, size: 16, color: Color(0xff4fc3f7))),
                Text('  ·  ${agoLabel(post.date)}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
              ]),
            ),
            if (post.text.isNotEmpty && (post.photo != null || post.isVideo))
              Padding(padding: const EdgeInsets.only(top: 4), child: SocialText(post.text, maxLines: 4, style: const TextStyle(color: Colors.white, fontSize: 14.5, shadows: [Shadow(blurRadius: 4)]))),
            if (post.poll != null) Padding(padding: const EdgeInsets.only(top: 6), child: PollView(post: post, onChanged: widget.onChanged)),
            if (post.reactions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [for (final (k, e) in kPostReactions) if ((post.reactions[k] ?? 0) > 0) '$e ${post.reactions[k]}'].join('   '),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
          ]),
        ),
        if (post.isVideo && video != null && video.value.isInitialized)
          Positioned(left: 0, right: 0, bottom: widget.bottomPadding - 14, child: VideoProgressIndicator(video, allowScrubbing: true, colors: const VideoProgressColors(playedColor: RunaColors.gold, bufferedColor: Colors.white24, backgroundColor: Colors.white10))),
      ]),
    );
  }
}

// =====================================================================================================================
// Publicar: foto (recortada), clip de hasta 60 s o texto; historia con música; participar en un reto
// =====================================================================================================================

Future<bool?> openComposer(BuildContext context, {bool story = false, Challenge? challenge}) =>
    Navigator.of(context).push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => ComposerPage(story: story, challenge: challenge)));

class ComposerPage extends StatefulWidget {
  const ComposerPage({super.key, this.story = false, this.challenge});

  final bool story;
  final Challenge? challenge;

  @override
  State<ComposerPage> createState() => _ComposerPageState();
}

class _ComposerPageState extends State<ComposerPage> {
  final _text = TextEditingController();
  Uint8List? _photo;
  XFile? _clip;
  Duration? _clipLength;
  VideoPlayerController? _preview;
  late bool _story = widget.story;
  MusicTrack? _music;

  /// Segundo de la canción desde el que suena la historia (se eligen 20 s).
  int _musicStart = 0;
  double _progress = 0;
  bool _busy = false;

  /// Opciones de la encuesta (vacía = sin encuesta).
  final List<TextEditingController> _poll = [];

  @override
  void dispose() {
    _text.dispose();
    _preview?.dispose();
    for (final c in _poll) {
      c.dispose();
    }
    super.dispose();
  }

  void _togglePoll() => setState(() {
        if (_poll.isEmpty) {
          _poll.addAll([TextEditingController(), TextEditingController()]);
        } else {
          for (final c in _poll) {
            c.dispose();
          }
          _poll.clear();
        }
      });

  Future<void> _mention() async {
    final tags = await pickMentions(context);
    if (tags == null || !mounted) return;
    final sep = _text.text.isEmpty || _text.text.endsWith(' ') ? '' : ' ';
    _text.text = '${_text.text}$sep$tags ';
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
  }

  Widget _pollEditor() => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: RunaColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: RunaColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('📊 Encuesta', style: TextStyle(fontWeight: FontWeight.w900))),
            IconButton(visualDensity: VisualDensity.compact, tooltip: 'Quitar encuesta', icon: const Icon(CupertinoIcons.xmark, size: 18), onPressed: _togglePoll),
          ]),
          const Text('Tu texto es la pregunta. Ej.: «¿Quién gana la final?»', style: TextStyle(color: RunaColors.muted, fontSize: 12.5)),
          for (var i = 0; i < _poll.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                key: ValueKey('poll-option-$i'),
                controller: _poll[i],
                maxLength: 60,
                decoration: InputDecoration(
                  hintText: 'Opción ${i + 1}',
                  counterText: '',
                  isDense: true,
                  suffixIcon: _poll.length > 2
                      ? IconButton(
                          icon: const Icon(CupertinoIcons.minus_circle, size: 18),
                          onPressed: () => setState(() => _poll.removeAt(i).dispose()),
                        )
                      : null,
                ),
              ),
            ),
          if (_poll.length < 4)
            TextButton.icon(onPressed: () => setState(() => _poll.add(TextEditingController())), icon: const Icon(CupertinoIcons.add), label: const Text('Agregar opción')),
        ]),
      );

  Future<void> _pickPhoto() async {
    final bytes = await pickAndCropImage(context, title: _story ? 'Foto para tu historia' : 'Foto para publicar', aspectRatio: _story ? 9 / 16 : null);
    if (bytes == null || !mounted) return;
    _preview?.dispose();
    setState(() {
      _photo = bytes;
      _clip = null;
      _preview = null;
    });
  }

  Future<void> _pickClip(ImageSource source) async {
    try {
      final file = await ImagePicker().pickVideo(source: source, maxDuration: const Duration(seconds: 60));
      if (file == null || !mounted) return;
      final preview = VideoPlayerController.file(File(file.path));
      await preview.initialize();
      if (!mounted) {
        preview.dispose();
        return;
      }
      if (preview.value.duration > const Duration(seconds: 61)) {
        preview.dispose();
        showRunaSnack(context, 'El clip dura ${preview.value.duration.inSeconds} s: el máximo es 60 s. Recórtalo en tu galería y vuelve a elegirlo.', error: true);
        return;
      }
      preview
        ..setLooping(true)
        ..setVolume(0)
        ..play();
      _preview?.dispose();
      setState(() {
        _clip = file;
        _clipLength = preview.value.duration;
        _preview = preview;
        _photo = null;
        _story = false;
      });
    } on PlatformException {
      if (mounted) showRunaSnack(context, 'Permite el acceso a tus videos en los ajustes del teléfono.', error: true);
    }
  }

  Future<void> _pickMusic() async {
    try {
      final tracks = await RunaScope.of(context).api.music(_token(context));
      if (!mounted) return;
      if (tracks.isEmpty) {
        showRunaSnack(context, 'La organización aún no sube canciones para historias.');
        return;
      }
      final picked = await showModalBottomSheet<MusicTrack>(context: context, isScrollControlled: true, builder: (_) => _MusicSheet(tracks: tracks));
      if (picked == null || !mounted) return;
      // Elegir qué 20 segundos de la canción suenan.
      final start = await showModalBottomSheet<int>(context: context, isScrollControlled: true, isDismissible: false, builder: (_) => MusicTrimSheet(track: picked));
      if (start != null && mounted) {
        setState(() {
          _music = picked;
          _musicStart = start;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _send() async {
    final api = RunaScope.of(context).api;
    final token = _token(context);
    setState(() {
      _busy = true;
      _progress = 0;
    });
    try {
      final poll = _story ? const <String>[] : [for (final c in _poll) if (c.text.trim().isNotEmpty) c.text.trim()];
      if (_poll.isNotEmpty && !_story && poll.length < 2) {
        throw const RunaApiException('La encuesta necesita al menos 2 opciones.');
      }
      if (poll.isNotEmpty && _text.text.trim().isEmpty) {
        throw const RunaApiException('Escribe la pregunta de tu encuesta.');
      }
      String? upload;
      if (_clip != null) {
        _preview?.pause();
        final bytes = await _clip!.readAsBytes();
        upload = await api.uploadClip(token, bytes, onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        });
      }
      final msg = await api.createPost(token, text: _text.text, photo: _photo, story: _story, clipUpload: upload, challengeId: widget.challenge?.id, musicId: _story ? _music?.id : null, musicStart: _musicStart, poll: poll);
      if (!mounted) return;
      showRunaSnack(context, msg);
      if (widget.challenge != null) celebrate(context);
      Navigator.of(context).pop(true);
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.challenge != null ? '🏆 ${widget.challenge!.title}' : (_story ? 'Nueva historia' : 'Nueva publicación')),
        actions: [
          TextButton(
            key: const ValueKey('post-send'),
            onPressed: _busy ? null : _send,
            child: Text(_busy ? (_clip != null && _progress < 1 ? 'Subiendo ${(_progress * 100).round()}%' : 'Publicando…') : 'Publicar', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (_busy && _clip != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: LinearProgressIndicator(value: _progress)),
        TextField(
          key: const ValueKey('post-text'),
          controller: _text,
          maxLength: _story ? 200 : 1000,
          maxLines: 4,
          minLines: 2,
          decoration: InputDecoration(hintText: _story ? 'Texto para tu historia (opcional)' : '¿Qué jugaste hoy? Cuenta tu booyah…'),
        ),
        if (_photo != null)
          Stack(children: [
            ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(_photo!, width: double.infinity, fit: BoxFit.cover)),
            Positioned(right: 6, top: 6, child: IconButton.filled(onPressed: () => setState(() => _photo = null), icon: const Icon(CupertinoIcons.xmark))),
          ]),
        if (preview != null && preview.value.isInitialized)
          Stack(children: [
            ClipRRect(borderRadius: BorderRadius.circular(16), child: AspectRatio(aspectRatio: preview.value.aspectRatio, child: VideoPlayer(preview))),
            Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                child: Text('🎬 ${_clipLength?.inSeconds ?? 0} s', style: const TextStyle(color: Colors.white)),
              ),
            ),
            Positioned(
              right: 6,
              top: 6,
              child: IconButton.filled(
                onPressed: () {
                  _preview?.dispose();
                  setState(() {
                    _preview = null;
                    _clip = null;
                  });
                },
                icon: const Icon(CupertinoIcons.xmark),
              ),
            ),
          ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(key: const ValueKey('add-photo'), onPressed: _busy ? null : _pickPhoto, icon: const Icon(CupertinoIcons.photo), label: const Text('Foto')),
          if (!_story) ...[
            OutlinedButton.icon(key: const ValueKey('add-clip'), onPressed: _busy ? null : () => _pickClip(ImageSource.gallery), icon: const Icon(CupertinoIcons.film), label: const Text('Clip (galería)')),
            OutlinedButton.icon(onPressed: _busy ? null : () => _pickClip(ImageSource.camera), icon: const Icon(CupertinoIcons.videocam_fill), label: const Text('Grabar clip')),
          ],
          if (_story) OutlinedButton.icon(key: const ValueKey('add-music'), onPressed: _busy ? null : _pickMusic, icon: const Icon(CupertinoIcons.music_note_2), label: Text(_music == null ? 'Música' : '${_music!.label} · desde ${formatClock(_musicStart)}')),
          OutlinedButton.icon(key: const ValueKey('add-mention'), onPressed: _busy ? null : _mention, icon: const Icon(CupertinoIcons.at), label: const Text('Etiquetar')),
          if (!_story && _poll.isEmpty) OutlinedButton.icon(key: const ValueKey('add-poll'), onPressed: _busy ? null : _togglePoll, icon: const Icon(CupertinoIcons.chart_bar_alt_fill), label: const Text('Encuesta')),
        ]),
        if (_poll.isNotEmpty && !_story) _pollEditor(),
        if (widget.challenge == null && _clip == null)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _story,
            onChanged: _busy ? null : (v) => setState(() => _story = v),
            title: const Text('Publicar como historia (24 h)'),
            subtitle: const Text('Las historias llevan foto y pueden tener música de fondo.'),
          ),
        const SizedBox(height: 8),
        const Text('Clips de hasta 60 segundos (se publican en 720p). Sin enlaces, teléfonos ni insultos: lo inapropiado se reporta y se oculta.',
            style: TextStyle(color: RunaColors.muted, fontSize: 12.5)),
      ]),
    );
  }
}

class _MusicSheet extends StatefulWidget {
  const _MusicSheet({required this.tracks});

  final List<MusicTrack> tracks;

  @override
  State<_MusicSheet> createState() => _MusicSheetState();
}

class _MusicSheetState extends State<_MusicSheet> {
  VideoPlayerController? _player;
  int? _playing;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _preview(MusicTrack t) async {
    await _player?.dispose();
    if (_playing == t.id) {
      setState(() {
        _player = null;
        _playing = null;
      });
      return;
    }
    final p = VideoPlayerController.networkUrl(Uri.parse(t.url));
    setState(() {
      _player = p;
      _playing = t.id;
    });
    try {
      await p.initialize();
      await p.play();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('Música para tu historia', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          Expanded(
            child: ListView(children: [
              for (final t in widget.tracks)
                ListTile(
                  leading: IconButton(icon: Icon(_playing == t.id ? CupertinoIcons.pause_circle_fill : CupertinoIcons.play_circle_fill, color: RunaColors.goldText, size: 34), onPressed: () => _preview(t)),
                  title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([if (t.artist.isNotEmpty) t.artist, if (t.duration != null) '${t.duration! ~/ 60}:${(t.duration! % 60).toString().padLeft(2, '0')}'].join(' · ')),
                  trailing: FilledButton(onPressed: () => Navigator.pop(context, t), child: const Text('Usar')),
                ),
            ]),
          ),
        ]),
      );
}

/// Segundos que dura cada historia (foto, texto y el fragmento de música).
const kStorySeconds = 20;

String formatClock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Elige qué [kStorySeconds] segundos de la canción suenan en la historia: barra para mover el inicio y escucha en bucle.
class MusicTrimSheet extends StatefulWidget {
  const MusicTrimSheet({super.key, required this.track});

  final MusicTrack track;

  @override
  State<MusicTrimSheet> createState() => _MusicTrimSheetState();
}

class _MusicTrimSheetState extends State<MusicTrimSheet> {
  VideoPlayerController? _player;
  int _start = 0;
  int _length = 0;
  bool _ready = false;

  int get _maxStart => (_length - kStorySeconds).clamp(0, 1 << 30);

  @override
  void initState() {
    super.initState();
    _length = widget.track.duration ?? 0;
    final p = VideoPlayerController.networkUrl(Uri.parse(widget.track.url));
    _player = p;
    p.initialize().then((_) {
      if (!mounted) return;
      setState(() {
        if (p.value.duration.inSeconds > 0) _length = p.value.duration.inSeconds;
        _ready = true;
      });
      p.addListener(_loop);
      _playFrom(_start);
    }).catchError((Object _) {
      if (mounted) setState(() => _ready = true);
    });
  }

  /// Repite solo el fragmento elegido.
  void _loop() {
    final p = _player;
    if (p == null || !p.value.isPlaying) return;
    if (p.value.position.inMilliseconds >= (_start + kStorySeconds) * 1000) _playFrom(_start);
  }

  Future<void> _playFrom(int second) async {
    final p = _player;
    if (p == null || !p.value.isInitialized) return;
    await p.seekTo(Duration(seconds: second));
    await p.play();
  }

  @override
  void dispose() {
    _player?.removeListener(_loop);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final end = _length > 0 ? (_start + kStorySeconds).clamp(0, _length) : _start + kStorySeconds;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Elige el fragmento', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(widget.track.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Mueve la barra: suenan $kStorySeconds segundos, de ${formatClock(_start)} a ${formatClock(end)}.', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          if (!_ready)
            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
          else if (_maxStart == 0)
            const Text('La canción es corta: suena completa.', style: TextStyle(fontSize: 13))
          else
            Slider(
              key: const ValueKey('music-trim'),
              value: _start.toDouble(),
              min: 0,
              max: _maxStart.toDouble(),
              divisions: _maxStart,
              label: formatClock(_start),
              activeColor: RunaColors.gold,
              onChanged: (v) => setState(() => _start = v.round()),
              onChangeEnd: (v) => _playFrom(v.round()),
            ),
          if (_ready && _maxStart > 0)
            Row(children: [
              Text(formatClock(0), style: const TextStyle(fontSize: 12)),
              const Spacer(),
              Text(formatClock(_length), style: const TextStyle(fontSize: 12)),
            ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(key: const ValueKey('music-trim-done'), onPressed: () => Navigator.pop(context, _start), child: const Text('Usar este fragmento'))),
          ]),
        ]),
      ),
    );
  }
}

// =====================================================================================================================
// Historias: ver (con música), reaccionar, responder; las mías muestran quién las vio
// =====================================================================================================================

class StoriesRow extends StatelessWidget {
  const StoriesRow({super.key, required this.stories, required this.onChanged, this.dark = false});

  final List<StoryGroup> stories;
  final VoidCallback onChanged;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final color = dark ? Colors.white : RunaColors.text;
    return SizedBox(
      height: 98,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(14, 8, 14, 4), children: [
        _bubble(
          context,
          label: 'Tu historia',
          color: color,
          child: Container(width: 58, height: 58, decoration: const BoxDecoration(shape: BoxShape.circle, color: RunaColors.ink), child: const Icon(CupertinoIcons.add, color: RunaColors.gold, size: 28)),
          onTap: () async {
            final done = await openComposer(context, story: true);
            if (done == true) onChanged();
          },
        ),
        for (var i = 0; i < stories.length; i++)
          _bubble(
            context,
            label: stories[i].mine ? 'Yo' : stories[i].author.nickname,
            color: color,
            child: Opacity(opacity: stories[i].allSeen && !stories[i].mine ? 0.55 : 1, child: RunaAvatar(name: stories[i].author.nickname, photo: stories[i].author.photo, size: 54, ring: true)),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => StoryViewerPage(groups: stories, initialGroup: i)));
              onChanged();
            },
          ),
      ]),
    );
  }

  Widget _bubble(BuildContext context, {required String label, required Widget child, required VoidCallback onTap, required Color color}) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 64,
            child: Column(children: [
              child,
              const SizedBox(height: 4),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
            ]),
          ),
        ),
      );
}

class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({super.key, required this.groups, this.initialGroup = 0});

  final List<StoryGroup> groups;
  final int initialGroup;

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage> {
  late int _group = widget.initialGroup;
  int _item = 0;
  Timer? _timer;
  double _elapsed = 0;
  bool _hold = false;
  VideoPlayerController? _music;
  final _reply = TextEditingController();
  final _replyFocus = FocusNode();
  final Map<int, String> _reacted = {};

  StoryGroup get _current => widget.groups[_group];
  StoryItem get _story => _current.items[_item];

  @override
  void initState() {
    super.initState();
    _replyFocus.addListener(() => setState(() => _hold = _replyFocus.hasFocus));
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (_hold || !mounted) return;
      setState(() => _elapsed += 0.1);
      if (_elapsed >= kStorySeconds) _next();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _music?.dispose();
    _reply.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  void _show() {
    _elapsed = 0;
    final story = _story;
    if (!_current.mine) RunaScope.of(context).api.markStoryViewed(_token(context), story.id).catchError((Object _) {});
    _music?.dispose();
    _music = null;
    final track = story.music;
    if (track != null) {
      final m = VideoPlayerController.networkUrl(Uri.parse(track.url));
      _music = m;
      m.initialize().then((_) {
        if (!mounted || _music != m) return;
        m.seekTo(Duration(seconds: track.start));
        m.play();
      }).catchError((Object _) {});
    }
    setState(() {});
  }

  void _next() {
    if (_item + 1 < _current.items.length) {
      _item++;
    } else if (_group + 1 < widget.groups.length) {
      _group++;
      _item = 0;
    } else {
      _timer?.cancel();
      Navigator.of(context).maybePop();
      return;
    }
    _show();
  }

  void _prev() {
    if (_item > 0) {
      _item--;
    } else if (_group > 0) {
      _group--;
      _item = 0;
    }
    _show();
  }

  Future<void> _react(String type) async {
    HapticFeedback.mediumImpact();
    setState(() => _reacted[_story.id] = type);
    try {
      await RunaScope.of(context).api.reactToStory(_token(context), _story.id, type);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _sendReply() async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    _reply.clear();
    _replyFocus.unfocus();
    try {
      await RunaScope.of(context).api.replyToStory(_token(context), _story.id, text);
      if (mounted) showRunaSnack(context, 'Respuesta enviada a ${_current.author.nickname}.');
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _delete() async {
    setState(() => _hold = true);
    _music?.pause();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar esta historia?'),
        content: const Text('Se quita para todos y no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      setState(() => _hold = false);
      _music?.play();
      return;
    }
    try {
      await RunaScope.of(context).api.deletePost(_token(context), _story.id);
      if (!mounted) return;
      showRunaSnack(context, 'Historia borrada.');
      Navigator.of(context).pop();
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() => _hold = false);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  void _openAuthor() {
    _hold = true;
    _music?.pause();
    openProfile(context, _current.author);
  }

  @override
  Widget build(BuildContext context) {
    final story = _story;
    final mine = _current.mine;
    final myReaction = _reacted[story.id] ?? story.myReaction;
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        onTapUp: (d) => d.localPosition.dx < MediaQuery.sizeOf(context).width / 3 ? _prev() : _next(),
        onLongPressStart: (_) => setState(() => _hold = true),
        onLongPressEnd: (_) => setState(() => _hold = false),
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 300) Navigator.of(context).maybePop();
        },
        child: Stack(fit: StackFit.expand, children: [
          if (story.photo != null) Image(image: CachedNetworkImageProvider(story.photo!), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          if (story.text.isNotEmpty)
            Positioned(
              left: 20,
              right: 20,
              bottom: 140,
              child: Text(story.text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 8)])),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                Row(children: [
                  for (var i = 0; i < _current.items.length; i++)
                    Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: Colors.white24),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(widthFactor: i < _item ? 1 : (i == _item ? (_elapsed / kStorySeconds).clamp(0, 1) : 0), child: Container(color: Colors.white)),
                      ),
                    ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  RunaAvatar(key: const ValueKey('story-author'), name: _current.author.nickname, photo: _current.author.photo, size: 38, onTap: _openAuthor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: _openAuthor,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_current.author.nickname, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        Text(
                          [agoLabel(story.date), if (story.music != null) '🎵 ${story.music!.label}'].join('  ·  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ]),
                    ),
                  ),
                  if (mine)
                    IconButton(
                      key: const ValueKey('story-delete'),
                      tooltip: 'Borrar historia',
                      icon: const Icon(CupertinoIcons.trash, color: Colors.white),
                      onPressed: _delete,
                    ),
                  IconButton(icon: const Icon(CupertinoIcons.xmark, color: Colors.white), onPressed: () => Navigator.of(context).pop()),
                ]),
              ]),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: mine
                    ? Center(
                        child: TextButton.icon(
                          key: const ValueKey('story-viewers'),
                          onPressed: () async {
                            setState(() => _hold = true);
                            await showReactionsWho(context, () => RunaScope.of(context).api.storyViewers(_token(context), story.id), title: 'Vistas de tu historia');
                            if (mounted) setState(() => _hold = false);
                          },
                          icon: const Icon(CupertinoIcons.eye_fill, color: Colors.white),
                          label: Text('${story.views ?? 0} vistas · ${story.reactions ?? 0} reacciones', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        ),
                      )
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                          for (final (key, emoji) in kPostReactions)
                            GestureDetector(
                              key: ValueKey('story-react-$key'),
                              onTap: () => _react(key),
                              child: AnimatedScale(scale: myReaction == key ? 1.35 : 1, duration: const Duration(milliseconds: 180), child: Text(emoji, style: const TextStyle(fontSize: 32))),
                            ),
                        ]),
                        const SizedBox(height: 8),
                        TextField(
                          key: const ValueKey('story-reply'),
                          controller: _reply,
                          focusNode: _replyFocus,
                          style: const TextStyle(color: Colors.white),
                          maxLength: 500,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Responder a ${_current.author.nickname}…',
                            hintStyle: const TextStyle(color: Colors.white60),
                            filled: true,
                            fillColor: Colors.white12,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                            suffixIcon: IconButton(icon: const Icon(CupertinoIcons.paperplane_fill, color: RunaColors.gold), onPressed: _sendReply),
                          ),
                          onSubmitted: (_) => _sendReply(),
                        ),
                      ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// =====================================================================================================================
// Retos
// =====================================================================================================================

class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key});

  @override
  State<ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<ChallengesPage> {
  (List<Challenge>, List<Challenge>)? _data;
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
    final token = _token(context);
    if (token.isEmpty) return;
    try {
      final data = await RunaScope.of(context).api.challenges(token);
      if (mounted) setState(() => _data = data);
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  String _left(DateTime? end) {
    if (end == null) return '';
    final d = end.difference(DateTime.now());
    if (d.isNegative) return 'Terminó';
    if (d.inHours >= 24) return 'Quedan ${d.inDays} d';
    if (d.inHours >= 1) return 'Quedan ${d.inHours} h ${d.inMinutes % 60} min';
    return 'Quedan ${d.inMinutes} min';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final signedIn = _token(context).isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: RunaTopBar(title: 'Comunidad', bottom: const CommunitySections(), onNotifications: () => openNotifications(context), onSupport: () => openSupport(context)),
      body: RefreshIndicator(
        onRefresh: _load,
        edgeOffset: MediaQuery.paddingOf(context).top,
        child: ListView(padding: EdgeInsets.zero, children: [
          const TopInset(),
          PageBody(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SectionTitle(title: 'Retos', accent: 'activos'),
              const Text('Sube una foto o un clip al reto y la comunidad vota con 🔥. Solo cuentan los votos de cuentas con ID de Free Fire. La organización confirma al ganador y le envía los 💎 a su ID.',
                  style: TextStyle(color: RunaColors.muted, fontSize: 13)),
              const SizedBox(height: 10),
              if (!signedIn) const Text('Ingresa con Gmail para participar.'),
              if (_error != null && data == null) NoticeBox(icon: CupertinoIcons.wifi_exclamationmark, title: 'Sin conexión', message: _error!),
              if (signedIn && data == null && _error == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
              if (data != null && data.$1.isEmpty) const Panel(accent: false, child: Text('No hay retos activos ahora. ¡Vuelve pronto!', textAlign: TextAlign.center)),
              for (final c in data?.$1 ?? const <Challenge>[])
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [RunaColors.ink, Color(0xff3a2a0c)]), borderRadius: BorderRadius.circular(22)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(c.title, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900))),
                      if (c.diamonds > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(gradient: RunaColors.goldGradient, borderRadius: BorderRadius.circular(20)),
                          child: Text('${c.diamonds} 💎', style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w900)),
                        ),
                    ]),
                    if (c.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(c.description, style: const TextStyle(color: Colors.white70))),
                    const SizedBox(height: 8),
                    Text('${c.kind} · ${_left(c.ends)} · ${c.participants} participantes', style: const TextStyle(color: Color(0xffffd56a), fontSize: 12.5)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: ValueKey('join-${c.id}'),
                          onPressed: c.joined
                              ? null
                              : () async {
                                  final done = await openComposer(context, challenge: c);
                                  if (done == true) await _load();
                                },
                          icon: Icon(c.joined ? CupertinoIcons.checkmark_alt : CupertinoIcons.add),
                          label: Text(c.joined ? 'Ya participas' : 'Participar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38)),
                        onPressed: () => pushPage(context, ChallengeRankingPage(challenge: c)),
                        child: const Text('Ranking'),
                      ),
                    ]),
                  ]),
                ),
              if ((data?.$2 ?? const []).isNotEmpty) ...[
                const SectionTitle(title: 'Ganadores', accent: 'recientes'),
                for (final c in data!.$2)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => pushPage(context, ChallengeRankingPage(challenge: c)),
                    leading: c.winner == null ? const CircleAvatar(child: Text('🏆')) : RunaAvatar(name: c.winner!.nickname, photo: c.winner!.photo),
                    title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(c.winner != null ? '🏆 ${c.winner!.nickname}${c.diamonds > 0 ? ' · ${c.diamonds} 💎' : ''}' : 'La organización está confirmando al ganador'),
                  ),
              ],
            ]),
          ),
          const BottomInset(extra: 28),
        ]),
      ),
    );
  }
}

class ChallengeRankingPage extends StatefulWidget {
  const ChallengeRankingPage({super.key, required this.challenge});

  final Challenge challenge;

  @override
  State<ChallengeRankingPage> createState() => _ChallengeRankingPageState();
}

class _ChallengeRankingPageState extends State<ChallengeRankingPage> {
  List<ChallengeEntry>? _rows;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rows != null) return;
    RunaScope.of(context).api.challengeRanking(_token(context), widget.challenge.id).then((v) {
      if (mounted) setState(() => _rows = v);
    }).catchError((Object _) {
      if (mounted) setState(() => _rows = const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      appBar: AppBar(title: Text('🏆 ${widget.challenge.title}')),
      body: rows == null
          ? const Center(child: CircularProgressIndicator())
          : rows.isEmpty
              ? const Center(child: Text('Aún no hay participantes.'))
              : GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.7),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final e = rows[i];
                    return GestureDetector(
                      onTap: () => pushPage(context, PostViewerPage(posts: [for (final r in rows) r.post], initial: i)),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(fit: StackFit.expand, children: [
                          if (e.post.thumb != null)
                            Image(image: CachedNetworkImageProvider(e.post.thumb!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: RunaColors.ink))
                          else
                            Container(color: RunaColors.ink, padding: const EdgeInsets.all(10), alignment: Alignment.center, child: Text(e.post.text, maxLines: 6, style: const TextStyle(color: Colors.white))),
                          if (e.post.isVideo) const Positioned(right: 8, top: 8, child: Icon(CupertinoIcons.play_fill, color: Colors.white)),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              color: Colors.black54,
                              child: Text('#${e.position} ${e.post.author.nickname} · ${e.votes} 🔥', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
    );
  }
}

// =====================================================================================================================
// Chats (tipo WhatsApp): historias arriba, solicitudes de mensaje y conversaciones
// =====================================================================================================================

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  ChatInbox? _inbox;
  List<StoryGroup> _stories = const [];
  String? _error;
  bool _started = false;
  Timer? _poll;
  int _lastBadge = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = RunaScope.of(context);
    if (_started && state.activity.friendsBadge != _lastBadge) unawaited(_load());
    _lastBadge = state.activity.friendsBadge;
    if (_started) return;
    _started = true;
    _load();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && TickerMode.of(context)) _load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final token = _token(context);
    if (token.isEmpty) return;
    final api = RunaScope.of(context).api;
    try {
      final inbox = await api.chats(token);
      final stories = await api.stories(token);
      if (mounted) {
        setState(() {
          _inbox = inbox;
          _stories = stories;
          _error = null;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _respond(MessageRequestItem r, bool accept) async {
    try {
      final msg = await RunaScope.of(context).api.respondMessageRequest(_token(context), r.id, accept: accept);
      if (!mounted) return;
      showRunaSnack(context, msg);
      await _load();
      if (accept && mounted) await pushPage(context, DirectChatPage(friend: r.card));
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _token(context).isNotEmpty;
    final inbox = _inbox;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: RunaTopBar(title: 'Comunidad', bottom: const CommunitySections(), onNotifications: () => openNotifications(context), onSupport: () => openSupport(context)),
      body: !signedIn
          ? Column(children: [
              const TopInset(),
              Expanded(
                child: PageBody(
                  child: EmptyState(icon: CupertinoIcons.chat_bubble_2, title: 'Tus chats', message: 'Ingresa con Gmail para conversar con jugadores y tu escuadra.', actionLabel: 'Ingresar', onAction: () => pushPage(context, const LoginPage())),
                ),
              ),
            ])
          : RefreshIndicator(
              onRefresh: _load,
              edgeOffset: MediaQuery.paddingOf(context).top,
              child: ListView(padding: EdgeInsets.zero, children: [
                const TopInset(),
                StoriesRow(stories: _stories, onChanged: _load),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('open-friends'),
                        onPressed: () async {
                          await pushPage(context, const FriendsPage());
                          await _load();
                        },
                        icon: const Icon(CupertinoIcons.person_2_fill),
                        label: const Text('Amigos y solicitudes'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Agregar amigos a mano (sin hacer match).
                    IconButton.filledTonal(
                      key: const ValueKey('add-friends'),
                      tooltip: 'Agregar amigos',
                      onPressed: () async {
                        await showAddFriends(context);
                        await _load();
                      },
                      icon: const Icon(CupertinoIcons.person_add_solid),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      key: const ValueKey('new-group'),
                      onPressed: () async {
                        await createChatGroup(context);
                        await _load();
                      },
                      icon: const Icon(CupertinoIcons.person_3_fill),
                      label: const Text('Nuevo grupo'),
                    ),
                  ]),
                ),
                if (_error != null && inbox == null) PageBody(child: NoticeBox(icon: CupertinoIcons.wifi_exclamationmark, title: 'Sin conexión', message: _error!)),
                if (inbox == null && _error == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                if (inbox != null && inbox.requests.isNotEmpty) ...[
                  const PageBody(padding: EdgeInsets.fromLTRB(16, 10, 16, 0), child: SectionTitle(title: 'Solicitudes de', accent: 'mensaje')),
                  for (final r in inbox.requests)
                    ListTile(
                      leading: RunaAvatar(name: r.card.nickname, photo: r.card.photo, size: 46, onTap: () => openProfile(context, r.card)),
                      title: Text(r.card.nickname, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(r.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(tooltip: 'Rechazar', icon: const Icon(CupertinoIcons.xmark_circle, color: RunaColors.muted), onPressed: () => _respond(r, false)),
                        FilledButton(key: ValueKey('accept-request-${r.id}'), onPressed: () => _respond(r, true), child: const Text('Aceptar')),
                      ]),
                    ),
                ],
                if (inbox != null) ...[
                  const PageBody(padding: EdgeInsets.fromLTRB(16, 10, 16, 0), child: SectionTitle(title: 'Mis', accent: 'chats')),
                  if (inbox.threads.isEmpty)
                    const PageBody(child: Panel(accent: false, child: Text('Aún no tienes conversaciones. Escríbele a un jugador desde su perfil o haz match en Match.', textAlign: TextAlign.center))),
                  for (final t in inbox.threads)
                    ListTile(
                      key: ValueKey('thread-${t.kind}-${t.id}'),
                      onTap: () async {
                        if (t.kind == 'escuadra') {
                          await pushPage(context, SquadChatPage(squadId: t.id, name: t.title.replaceFirst('🛡️ ', '')));
                        } else if (t.kind == 'grupo') {
                          await pushPage(context, GroupChatPage(groupId: t.id, name: t.title.replaceFirst('👥 ', '')));
                        } else if (t.card != null) {
                          await pushPage(context, DirectChatPage(friend: t.card!));
                        }
                        await _load();
                      },
                      leading: t.kind == 'escuadra'
                          ? const CircleAvatar(radius: 23, backgroundColor: RunaColors.ink, child: Icon(CupertinoIcons.shield_lefthalf_fill, color: RunaColors.gold))
                          : t.kind == 'grupo'
                          ? const CircleAvatar(radius: 23, backgroundColor: RunaColors.gold, child: Icon(CupertinoIcons.person_3_fill, color: RunaColors.ink))
                          : RunaAvatar(name: t.title, photo: t.photo, size: 46),
                      title: Text(t.title, style: TextStyle(fontWeight: t.unread > 0 ? FontWeight.w900 : FontWeight.w700)),
                      subtitle: Text(t.pending ? '⏳ Esperando que acepte · ${t.last}' : t.last, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(agoLabel(t.date), style: const TextStyle(fontSize: 11, color: RunaColors.muted)),
                        if (t.unread > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0xff16a34a), borderRadius: BorderRadius.circular(10)),
                            child: Text('${t.unread}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                          ),
                      ]),
                    ),
                ],
                const BottomInset(extra: 28),
              ]),
            ),
    );
  }
}

// =====================================================================================================================
// Perfil completo: publicaciones y amigos de un jugador
// =====================================================================================================================

class ProfileExtras extends StatefulWidget {
  const ProfileExtras({super.key, required this.playerId, required this.nickname});

  final int playerId;
  final String nickname;

  @override
  State<ProfileExtras> createState() => _ProfileExtrasState();
}

class _ProfileExtrasState extends State<ProfileExtras> {
  List<Post>? _posts;
  (int, int, List<FriendCard>)? _friends;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final api = RunaScope.of(context).api;
    final token = _token(context);
    api.playerPosts(token, widget.playerId).then((v) {
      if (mounted) setState(() => _posts = v);
    }).catchError((Object _) {
      if (mounted) setState(() => _posts = const []);
    });
    api.playerFriends(token, widget.playerId).then((v) {
      if (mounted) setState(() => _friends = v);
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final posts = _posts;
    final friends = _friends;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (friends != null) ...[
        Row(children: [
          Expanded(child: SectionTitle(title: 'Amigos', accent: '${friends.$1}')),
          if (friends.$1 > 0) TextButton(onPressed: () => pushPage(context, FriendsListPage(title: 'Amigos de ${widget.nickname}', friends: friends.$3)), child: const Text('Ver todos')),
        ]),
        if (friends.$2 > 0) Text('${friends.$2} en común contigo', style: const TextStyle(color: RunaColors.muted)),
        if (friends.$3.isNotEmpty)
          SizedBox(
            height: 96,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final f in friends.$3.take(15))
                GestureDetector(
                  onTap: () => openProfile(context, f),
                  child: SizedBox(
                    width: 74,
                    child: Column(children: [
                      const SizedBox(height: 8),
                      RunaAvatar(name: f.nickname, photo: f.photo, size: 54),
                      const SizedBox(height: 4),
                      Text(f.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
            ]),
          ),
      ],
      SectionTitle(title: 'Publicaciones', accent: '${posts?.length ?? ''}'),
      if (posts == null) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
      if (posts != null && posts.isEmpty) const Text('Aún no publica nada.', style: TextStyle(color: RunaColors.muted)),
      if (posts != null && posts.isNotEmpty)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 3, crossAxisSpacing: 3, childAspectRatio: 0.75),
          itemCount: posts.length,
          itemBuilder: (context, i) {
            final p = posts[i];
            return GestureDetector(
              onTap: () => pushPage(context, PostViewerPage(posts: posts, initial: i)),
              child: Stack(fit: StackFit.expand, children: [
                if (p.thumb != null)
                  Image(image: CachedNetworkImageProvider(p.thumb!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: RunaColors.ink))
                else
                  Container(color: RunaColors.ink, padding: const EdgeInsets.all(6), alignment: Alignment.center, child: Text(p.text, maxLines: 5, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11))),
                if (p.isVideo) const Positioned(right: 4, top: 4, child: Icon(CupertinoIcons.play_fill, color: Colors.white, size: 16)),
                Positioned(left: 4, bottom: 4, child: Text('🔥 ${p.likes}', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, shadows: [Shadow(blurRadius: 4)]))),
              ]),
            );
          },
        ),
    ]);
  }
}

class FriendsListPage extends StatelessWidget {
  const FriendsListPage({required this.title, required this.friends});

  final String title;
  final List<FriendCard> friends;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(children: [
          for (final f in friends)
            ListTile(
              onTap: () => openProfile(context, f),
              leading: RunaAvatar(name: f.nickname, photo: f.photo, size: 44),
              title: Row(children: [
                Flexible(child: Text(f.nickname, style: const TextStyle(fontWeight: FontWeight.w700))),
                if (f.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(CupertinoIcons.checkmark_seal_fill, size: 15, color: Color(0xff0ea5e9))),
              ]),
              subtitle: Text([if (f.squad.isNotEmpty) f.squad, if (f.canton.isNotEmpty) f.canton].join(' · ')),
            ),
        ]),
      );
}

// =====================================================================================================================
// Inicio social: historias, lo más nuevo de la comunidad y el reto activo (arriba de los eventos)
// =====================================================================================================================

class HomeSocialStrip extends StatefulWidget {
  const HomeSocialStrip({super.key});

  @override
  State<HomeSocialStrip> createState() => _HomeSocialStripState();
}

class _HomeSocialStripState extends State<HomeSocialStrip> {
  List<StoryGroup> _stories = const [];
  List<Post> _posts = const [];
  Challenge? _challenge;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final token = _token(context);
    if (token.isEmpty) return;
    final api = RunaScope.of(context).api;
    try {
      final results = await Future.wait([api.stories(token), api.feed(token), api.challenges(token)]);
      if (!mounted) return;
      final challenges = results[2] as (List<Challenge>, List<Challenge>);
      setState(() {
        _stories = results[0] as List<StoryGroup>;
        _posts = (results[1] as List<Post>).take(10).toList();
        _challenge = challenges.$1.isEmpty ? null : challenges.$1.first;
      });
    } on RunaApiException {
      // Sin conexión: el inicio sigue mostrando eventos y resultados.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_token(context).isEmpty) return const SizedBox.shrink();
    final challenge = _challenge;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 18),
      SectionTitle(title: 'Tu', accent: 'comunidad', action: 'Ver todo', onAction: () => ShellScope.go(context, RunaTab.feed)),
      StoriesRow(stories: _stories, onChanged: _load),
      if (challenge != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: InkWell(
            key: const ValueKey('home-challenge'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => ShellScope.go(context, RunaTab.challenges),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xff3a2a0c), RunaColors.ink]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: RunaColors.gold.withOpacity(0.5)),
              ),
              child: Row(children: [
                const Text('🏆', style: TextStyle(fontSize: 30)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('RETO ACTIVO', style: TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900, fontSize: 11.5, letterSpacing: 1)),
                    Text(challenge.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16.5)),
                    Text('${challenge.participants} participantes${challenge.diamonds > 0 ? ' · ${challenge.diamonds} 💎 de premio' : ''}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ]),
                ),
                const Icon(CupertinoIcons.chevron_right, color: RunaColors.gold),
              ]),
            ),
          ),
        ),
      if (_posts.isNotEmpty) ...[
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _posts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final post = _posts[i];
              return GestureDetector(
                onTap: () => pushPage(context, PostViewerPage(posts: _posts, initial: i)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 120,
                    child: Stack(fit: StackFit.expand, children: [
                      if (post.thumb != null)
                        Image(image: CachedNetworkImageProvider(post.thumb!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: RunaColors.card))
                      else
                        Container(color: RunaColors.card, padding: const EdgeInsets.all(8), alignment: Alignment.center, child: Text(post.text, maxLines: 6, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RunaColors.text, fontSize: 12))),
                      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xcc000000)]))),
                      if (post.isVideo) const Positioned(right: 6, top: 6, child: Icon(CupertinoIcons.play_fill, color: Colors.white, size: 18)),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Row(children: [
                          RunaAvatar(name: post.author.nickname, photo: post.author.photo, size: 22),
                          const SizedBox(width: 6),
                          Expanded(child: Text(post.author.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700))),
                        ]),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ],
      if (_posts.isEmpty && challenge == null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OutlinedButton.icon(onPressed: () => openComposer(context), icon: const Icon(CupertinoIcons.add), label: const Text('Publica tu primera jugada')),
        ),
    ]);
  }
}

// =====================================================================================================================
// Publicidad y sponsors del inicio: carrusel con borde dorado animado (se configura en el panel)
// =====================================================================================================================

class HomePromoCarousel extends StatefulWidget {
  const HomePromoCarousel({super.key});

  @override
  State<HomePromoCarousel> createState() => _HomePromoCarouselState();
}

class _HomePromoCarouselState extends State<HomePromoCarousel> with SingleTickerProviderStateMixin {
  List<Promo> _promos = const [];
  final _pager = PageController(viewportFraction: 0.92);
  AnimationController? _shine;
  Timer? _auto;
  int _index = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final token = _token(context);
    if (token.isEmpty) return;
    RunaScope.of(context).api.promos(token).then((promos) {
      if (!mounted) return;
      if (promos.isEmpty) return;
      setState(() {
        _promos = promos;
        _shine = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
      });
      _auto = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!mounted || _promos.length < 2 || !_pager.hasClients || !TickerMode.of(context)) return;
        _pager.animateToPage((_index + 1) % _promos.length, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      });
    }).catchError((Object _) {});
  }

  @override
  void dispose() {
    _auto?.cancel();
    _shine?.dispose();
    _pager.dispose();
    super.dispose();
  }

  void _open(Promo promo) {
    final link = promo.link;
    if (link == null) return;
    RunaScope.of(context).api.promoClick(_token(context), promo.id).catchError((Object _) {});
    openPhotoDownload(link);
  }

  @override
  Widget build(BuildContext context) {
    final shine = _shine;
    if (_promos.isEmpty || shine == null) return const SizedBox.shrink();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(children: [
        SizedBox(
          height: 176,
          child: PageView.builder(
            key: const ValueKey('home-promos'),
            controller: _pager,
            itemCount: _promos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) {
              final promo = _promos[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: AnimatedBuilder(
                  animation: shine,
                  builder: (context, child) => Container(
                    padding: const EdgeInsets.all(1.6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: SweepGradient(
                        colors: const [Color(0x33ffb800), RunaColors.gold, Color(0xfffff1c2), RunaColors.gold, Color(0x33ffb800)],
                        transform: GradientRotation(reduce ? 0 : shine.value * 6.283),
                      ),
                      boxShadow: [BoxShadow(color: RunaColors.gold.withOpacity(0.18), blurRadius: 18)],
                    ),
                    child: child,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: GestureDetector(
                      onTap: () => _open(promo),
                      child: Stack(fit: StackFit.expand, children: [
                        if (promo.image != null)
                          Image(image: CachedNetworkImageProvider(promo.image!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: RunaColors.card))
                        else
                          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xff3a2a0c), RunaColors.ink]))),
                        const DecoratedBox(
                          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xe6000000), Color(0x33000000)])),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(gradient: RunaColors.goldGradient, borderRadius: BorderRadius.circular(8)),
                              child: Text(promo.label.toUpperCase(), style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1)),
                            ),
                            const SizedBox(height: 6),
                            Text(promo.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1.1)),
                            if (promo.text.isNotEmpty)
                              Text(promo.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                            if (promo.link != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(color: RunaColors.gold, borderRadius: BorderRadius.circular(20)),
                                child: Text(promo.button.isEmpty ? 'Ver más' : promo.button, style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                              ),
                            ],
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_promos.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _promos.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: i == _index ? RunaColors.gold : RunaColors.lineStrong, borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ),
      ]),
    );
  }
}
