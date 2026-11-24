import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'photo_viewer_page.dart';
import 'widgets.dart';

class AlbumPage extends StatelessWidget {
  const AlbumPage({super.key, required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(album.name.toUpperCase())),
      body: album.photos.isEmpty
          ? const PageBody(
              child: EmptyState(
                icon: CupertinoIcons.photo_on_rectangle,
                title: 'Álbum vacío',
                message: 'Pronto subiremos las fotos de este evento.',
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: album.photos.length,
              itemBuilder: (context, index) {
                final photo = album.photos[index];
                return PhotoTile(
                  photo: photo,
                  favorite: state.isPhotoFavorite(photo.id),
                  onTap: () => pushPage(context, PhotoViewerPage(photos: album.photos, initialIndex: index)),
                );
              },
            ),
      bottomNavigationBar: album.photos.isEmpty
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Text(
                '${album.photos.length} FOTOS',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: RunaColors.muted, letterSpacing: 1.2),
              ),
            ),
    );
  }
}
