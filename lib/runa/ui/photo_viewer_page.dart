import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'links.dart';
import 'widgets.dart';

/// Visor a pantalla completa: deslizar, zoom y favoritos.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage(
      {super.key, required this.photos, required this.initialIndex});

  final List<Photo> photos;
  final int initialIndex;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final PageController _controller;
  late int _index;

  /// Reacciones por foto del servidor (me gusta, me encanta, me divierte…), cargadas al verla.
  final Map<int, PhotoReactions> _reactions = {};
  bool _picker = false;

  @override
  void initState() {
    super.initState();
    final count = widget.photos.length;
    _index = count == 0 ? 0 : widget.initialIndex.clamp(0, count - 1);
    _controller = PageController(initialPage: _index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadReactions());
  }

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  Future<void> _loadReactions() async {
    if (!mounted || widget.photos.isEmpty || _token.isEmpty) return;
    // La foto actual y sus vecinas.
    final ids = [
      for (var i = _index - 1; i <= _index + 1; i++)
        if (i >= 0 && i < widget.photos.length && widget.photos[i].ref > 0 && !_reactions.containsKey(widget.photos[i].ref)) widget.photos[i].ref,
    ];
    if (ids.isEmpty) return;
    try {
      final fresh = await RunaScope.of(context).api.photoReactions(_token, ids);
      if (mounted) setState(() => _reactions.addAll(fresh));
    } on RunaApiException {
      // Sin conexión: la barra queda sin cifras.
    }
  }

  Future<void> _react(Photo photo, String type) async {
    if (_token.isEmpty) {
      showRunaSnack(context, 'Ingresa con Gmail para reaccionar a las fotos.');
      return;
    }
    final mine = _reactions[photo.ref]?.mine;
    HapticFeedback.selectionClick();
    setState(() => _picker = false);
    try {
      final updated = await RunaScope.of(context).api.reactToPhoto(_token, photo.ref, mine == type ? null : type);
      if (mounted) setState(() => _reactions[photo.ref] = updated);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Widget _reactionBar(Photo photo) {
    final data = _reactions[photo.ref] ?? const PhotoReactions();
    final mine = data.mine;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_picker)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xee1d1a12), borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final entry in PhotoReactions.types.entries)
              Tooltip(
                message: PhotoReactions.labels[entry.key] ?? entry.key,
                child: InkWell(
                  key: ValueKey('react-${entry.key}'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _react(photo, entry.key),
                  child: AnimatedScale(
                    scale: mine == entry.key ? 1.3 : 1,
                    duration: const Duration(milliseconds: 150),
                    child: Padding(padding: const EdgeInsets.all(6), child: Text(entry.value, style: const TextStyle(fontSize: 28))),
                  ),
                ),
              ),
          ]),
        ),
      Row(children: [
        InkWell(
          key: const ValueKey('photo-react'),
          borderRadius: BorderRadius.circular(999),
          onTap: () => setState(() => _picker = !_picker),
          onLongPress: () => setState(() => _picker = true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: mine != null ? RunaColors.gold.withOpacity(0.25) : const Color(0x66ffffff),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: mine != null ? RunaColors.gold : Colors.white38),
            ),
            child: Text(
              mine != null ? '${PhotoReactions.types[mine]} ${PhotoReactions.labels[mine]}' : '👍 Reaccionar',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (data.total > 0)
          InkWell(
            key: const ValueKey('photo-reactions-who'),
            onTap: () => showReactionsWho(context, () => RunaScope.of(context).api.galleryReactionsWho(_token, photo.ref)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Text('${data.top.join()} ${data.total} · ver quiénes', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
            ),
          ),
      ]),
    ]);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    if (photos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: const Center(
            child: Text('No hay fotos.',
                style: TextStyle(color: RunaColors.onInkMuted))),
      );
    }

    final state = RunaScope.of(context);
    final photo = photos[_index];
    final favorite = state.isPhotoFavorite(photo.id);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _controller,
                itemCount: photos.length,
                onPageChanged: (i) {
                  setState(() {
                    _index = i;
                    _picker = false;
                  });
                  _loadReactions();
                },
                itemBuilder: (context, i) => LayoutBuilder(
                  builder: (context, constraints) => InteractiveViewer(
                    constrained: true,
                    minScale: 1,
                    maxScale: 5,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      height: constraints.maxHeight,
                      child: Image(
                        image: runaImageProvider(
                          photos[i].asset,
                          cacheWidth: (constraints.maxWidth *
                                  MediaQuery.devicePixelRatioOf(context))
                              .round()
                              .clamp(1, 2400),
                        ),
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        semanticLabel: photos[i].caption.isEmpty
                            ? null
                            : photos[i].caption,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(CupertinoIcons.photo,
                              color: Colors.white54, size: 52),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Cerrar',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(CupertinoIcons.xmark,
                              color: Colors.white),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                              color: const Color(0x990d0900),
                              borderRadius: BorderRadius.circular(999)),
                          child: Text(
                            '${_index + 1} / ${photos.length}',
                            style: const TextStyle(
                                fontFamily: kDisplayFont,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: -0.1),
                          ),
                        ),
                        const Spacer(),
                        if (photo.download.isNotEmpty)
                          IconButton(
                            key: const ValueKey('photo-download'),
                            tooltip: 'Descargar foto',
                            onPressed: () async {
                              HapticFeedback.selectionClick();
                              final opened = await openPhotoDownload(photo.download);
                              if (!context.mounted) return;
                              showRunaSnack(context, opened ? 'Descargando la foto en alta calidad…' : 'No se pudo abrir la descarga.', error: !opened);
                            },
                            icon: const Icon(CupertinoIcons.arrow_down_to_line, color: Color(0xffffd56a)),
                          ),
                        FavoriteButton(
                          active: favorite,
                          color: Colors.white,
                          semanticLabel: favorite
                              ? 'Quitar de favoritos'
                              : 'Guardar en favoritos',
                          onPressed: () => state.togglePhotoFavorite(photo.id),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (photo.caption.isNotEmpty || photo.ref > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xcc000000)],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 40, 20, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (photo.caption.isNotEmpty)
                            Text(photo.caption,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 15, height: 1.4)),
                          if (photo.ref > 0) ...[
                            if (photo.caption.isNotEmpty) const SizedBox(height: 12),
                            _reactionBar(photo),
                          ],
                        ],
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
