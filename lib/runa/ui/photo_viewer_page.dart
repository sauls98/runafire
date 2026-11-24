import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'widgets.dart';

/// Visor a pantalla completa: deslizar, zoom y favoritos.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({super.key, required this.photos, required this.initialIndex});

  final List<Photo> photos;
  final int initialIndex;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    final count = widget.photos.length;
    _index = count == 0 ? 0 : widget.initialIndex.clamp(0, count - 1);
    _controller = PageController(initialPage: _index);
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
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: const Center(child: Text('No hay fotos.', style: TextStyle(color: RunaColors.onInkMuted))),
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
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _controller,
                itemCount: photos.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Hero(
                      tag: photos[i].id,
                      child: RunaImage(
                        asset: photos[i].asset,
                        fit: BoxFit.contain,
                        decodeWidth: 1440,
                        semanticLabel: photos[i].caption.isEmpty ? null : photos[i].caption,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(CupertinoIcons.xmark, color: Colors.white),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: const Color(0x990d0900), borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        '${_index + 1} / ${photos.length}',
                        style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 1),
                      ),
                    ),
                    const Spacer(),
                    FavoriteButton(
                      active: favorite,
                      color: Colors.white,
                      semanticLabel: favorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
                      onPressed: () => state.togglePhotoFavorite(photo.id),
                    ),
                  ],
                ),
              ),
            ),
            if (photo.caption.isNotEmpty)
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
                      child: Text(photo.caption, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4)),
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
