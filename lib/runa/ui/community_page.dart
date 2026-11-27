import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'album_page.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'news_detail_page.dart';
import 'photo_viewer_page.dart';
import 'modules.dart';
import 'widgets.dart';

/// Noticias y fotos de todos los eventos.
class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: RunaTopBar(
          title: 'Comunidad',
          bottom: const CommunitySections(),
          onNotifications: () => openNotifications(context),
          onSupport: () => openSupport(context),
        ),
        body: Column(
          children: [
            const TopInset(),
            const ColoredBox(
              color: Colors.transparent,
              child: TabBar(
                tabs: [
                  Tab(text: 'NOTICIAS', icon: Icon(CupertinoIcons.news_solid, size: 20), iconMargin: EdgeInsets.only(bottom: 2)),
                  Tab(text: 'GALERÍA', icon: Icon(CupertinoIcons.photo_fill_on_rectangle_fill, size: 20), iconMargin: EdgeInsets.only(bottom: 2)),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: RunaColors.ink,
                backgroundColor: RunaColors.gold,
                onRefresh: () => state.refresh(force: true),
                child: const TabBarView(children: [_NewsTab(), _GalleryTab()]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewsTab extends StatelessWidget {
  const _NewsTab();

  @override
  Widget build(BuildContext context) {
    final news = RunaScope.of(context).content!.news;
    if (news.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: const [
          EmptyState(icon: CupertinoIcons.news, title: 'Sin noticias', message: 'Pronto publicaremos novedades.'),
        ],
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(0, 16, 0, 28 + MediaQuery.paddingOf(context).bottom),
      itemCount: news.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) => PageBody(
        child: NewsCard(
          item: news[index],
          large: index == 0,
          onTap: () => pushPage(context, NewsDetailPage(item: news[index])),
        ),
      ),
    );
  }
}

class _GalleryTab extends StatelessWidget {
  const _GalleryTab();

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final content = state.content!;
    final favorites = content.allPhotos.where((p) => state.isPhotoFavorite(p.id)).toList(growable: false);

    return CustomScrollView(
      slivers: [
        if (content.albums.isEmpty)
          const SliverToBoxAdapter(
            child: PageBody(
              padding: EdgeInsets.all(18),
              child: EmptyState(icon: CupertinoIcons.photo_on_rectangle, title: 'Sin álbumes', message: 'Las fotos de cada evento aparecerán aquí.'),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.86,
              ),
              itemCount: content.albums.length,
              itemBuilder: (context, index) => _AlbumCard(album: content.albums[index]),
            ),
          ),
        if (favorites.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: PageBody(
              padding: EdgeInsets.fromLTRB(18, 26, 18, 0),
              child: SectionTitle(title: 'Mis fotos', accent: 'favoritas'),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: favorites.length,
              itemBuilder: (context, index) => PhotoTile(
                photo: favorites[index],
                favorite: true,
                onTap: () => pushPage(context, PhotoViewerPage(photos: favorites, initialIndex: index)),
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: BottomInset(extra: 28)),
      ],
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) {
    final cover = album.cover;
    return Panel(
      accent: false,
      padding: EdgeInsets.zero,
      onTap: () => pushPage(context, AlbumPage(album: album)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(kRunaRadius)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RunaImage(asset: cover?.thumb ?? '', decodeWidth: 480),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Tag(label: '${album.photos.length}', tone: TagTone.ink, icon: CupertinoIcons.photo),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Text(
              album.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
