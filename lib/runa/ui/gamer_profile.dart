import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../platform_models.dart';
import '../runa_api.dart';
import '../social_models.dart';
import '../theme.dart';
import 'discover_page.dart';
import 'feed_pages.dart';
import 'links.dart';
import 'platform_pages.dart';
import 'profile_page.dart';
import 'social_plus.dart';
import 'social_profile_page.dart';
import 'widgets.dart';

/// Perfil gamer (estilo red social): portada con el color del jugador, avatar con anillo dorado y nivel RUNA XP,
/// frase, datos, cifras, insignias y pestañas Publicaciones · Fotos · Estadísticas · Info. Lo usan mi perfil y el de
/// cualquier jugador.
class GamerProfileView extends StatefulWidget {
  const GamerProfileView({
    super.key,
    required this.profile,
    required this.isMe,
    this.actions,
    this.menu,
    this.onEdit,
    this.onSettings,
    this.onRefresh,
    this.banner,
  });

  final PublicPlayerProfile profile;
  final bool isMe;

  /// Botones de amistad / mensaje (perfil de otro jugador).
  final Widget? actions;

  /// Menú de la portada (reportar, bloquear).
  final Widget? menu;
  final VoidCallback? onEdit;
  final VoidCallback? onSettings;
  final Future<void> Function()? onRefresh;

  /// Aviso opcional bajo las cifras (p. ej. «Vincula tu ID de Free Fire»).
  final Widget? banner;

  @override
  State<GamerProfileView> createState() => _GamerProfileViewState();
}

class _GamerProfileViewState extends State<GamerProfileView> {
  int _tab = 0;
  List<Post>? _posts;
  (int, int, List<FriendCard>)? _friends;
  bool _started = false;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';
  PublicPlayerProfile get p => widget.profile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    final api = RunaScope.of(context).api;
    final token = _token;
    final id = p.card.id;
    try {
      final posts = await api.playerPosts(token, id);
      if (mounted) setState(() => _posts = posts);
    } on RunaApiException {
      if (mounted) setState(() => _posts = const []);
    }
    try {
      final friends = await api.playerFriends(token, id);
      if (mounted) setState(() => _friends = friends);
    } on RunaApiException {
      // Sin amigos visibles.
    }
  }

  Color get _accent {
    final hex = p.profile.color.replaceAll('#', '');
    final value = int.tryParse(hex.length == 6 ? 'ff$hex' : hex, radix: 16);
    return value == null ? RunaColors.gold : Color(value);
  }

  void _openFriends() {
    final friends = _friends;
    if (friends == null || friends.$3.isEmpty) return;
    pushPage(context, FriendsListPage(title: widget.isMe ? 'Mis amigos' : 'Amigos de ${p.card.nickname}', friends: friends.$3));
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    return RefreshIndicator(
      color: RunaColors.ink,
      backgroundColor: RunaColors.gold,
      edgeOffset: top,
      onRefresh: () async {
        await widget.onRefresh?.call();
        await _loadExtras();
      },
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _header(top, canPop)),
        SliverPersistentHeader(pinned: true, delegate: _TabsHeader(selected: _tab, onSelect: (i) => setState(() => _tab = i), top: top)),
        ..._tabContent(),
        SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 120)),
      ]),
    );
  }

  // --- Portada, avatar, datos y cifras ----------------------------------------------------------------------------

  Widget _header(double top, bool canPop) {
    final accent = _accent;
    final squad = p.card.squad;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: top + 236,
        child: Stack(clipBehavior: Clip.none, children: [
          // Portada: degradado del color del jugador hacia el negro, con el emblema y destellos dorados.
          Positioned.fill(
            bottom: 58,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [accent.withOpacity(0.85), Color.lerp(accent, RunaColors.ink, 0.65)!, RunaColors.paper],
                  stops: const [0, 0.55, 1],
                ),
              ),
              child: Stack(children: [
                Positioned(right: -30, top: top - 10, child: Opacity(opacity: 0.12, child: Image.asset(kRunaEmblemLarge, width: 230, cacheWidth: 460))),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 90,
                  child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000a0907), RunaColors.paper]))),
                ),
              ]),
            ),
          ),
          // Barra superior.
          Positioned(
            left: 4,
            right: 4,
            top: top + 4,
            child: Row(children: [
              if (canPop)
                IconButton(icon: const Icon(CupertinoIcons.back, color: Colors.white), onPressed: () => Navigator.of(context).maybePop())
              else
                const SizedBox(width: 12),
              Expanded(
                child: Text(widget.isMe ? 'MI PERFIL' : 'PERFIL GAMER',
                    style: const TextStyle(color: Colors.white, fontFamily: kDisplayFont, fontWeight: FontWeight.w800, letterSpacing: 1.2, fontSize: 14)),
              ),
              if (widget.isMe)
                IconButton(
                  key: const ValueKey('profile-saved'),
                  tooltip: 'Guardados',
                  icon: const Icon(CupertinoIcons.bookmark_fill, color: Colors.white),
                  onPressed: () => pushPage(context, const SavedPostsPage()),
                ),
              if (widget.onSettings != null)
                IconButton(key: const ValueKey('profile-settings'), tooltip: 'Ajustes', icon: const Icon(CupertinoIcons.gear_alt_fill, color: Colors.white), onPressed: widget.onSettings),
              if (widget.menu != null) widget.menu!,
            ]),
          ),
          // Avatar con anillo dorado y nivel.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: GestureDetector(
                onTap: p.card.photo == null ? null : () => pushPage(context, ZoomImagePage(url: p.card.photo!)),
                child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RunaColors.goldGradient,
                      boxShadow: [BoxShadow(color: RunaColors.gold.withOpacity(0.45), blurRadius: 28)],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: RunaColors.paper),
                      child: RunaAvatar(name: p.card.nickname, photo: p.card.photo, size: 108),
                    ),
                  ),
                  Positioned(
                    bottom: -10,
                    child: GestureDetector(
                      onTap: widget.isMe ? () => _openRanking() : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: RunaColors.ink, borderRadius: BorderRadius.circular(20), border: Border.all(color: RunaColors.gold, width: 1.5)),
                        child: Text('NV ${p.level}', style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900, fontSize: 12.5, letterSpacing: 0.5)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: GestureDetector(
                key: const ValueKey('edit-display-name'),
                onTap: widget.isMe
                    ? () async {
                        await editDisplayName(context);
                        await widget.onRefresh?.call();
                      }
                    : null,
                child: Text(p.card.nickname, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: -0.6, color: RunaColors.text)),
              ),
            ),
            if (widget.isMe)
              GestureDetector(
                onTap: () async {
                  await editDisplayName(context);
                  await widget.onRefresh?.call();
                },
                child: const Padding(padding: EdgeInsets.only(left: 6), child: Icon(CupertinoIcons.pencil, color: RunaColors.goldText, size: 20)),
              ),
            if (p.card.accountVerified)
              const Padding(padding: EdgeInsets.only(left: 6), child: Icon(CupertinoIcons.checkmark_seal_fill, color: RunaColors.gold, size: 24))
            else if (p.card.verified)
              const Padding(padding: EdgeInsets.only(left: 6), child: Icon(CupertinoIcons.checkmark_seal_fill, color: Color(0xff4fc3f7), size: 22)),
          ]),
          if (p.card.accountVerified)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('CUENTA VERIFICADA POR RUNA FIRE', style: TextStyle(color: RunaColors.gold, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
          const SizedBox(height: 2),
          Text(
            [if (p.title.isNotEmpty) p.title.toUpperCase(), if (p.card.uid.isNotEmpty) 'ID ${p.card.uid}'].join('  ·  '),
            style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 12.5),
          ),
          if (p.profile.status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('“${p.profile.status}”', textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.text, fontStyle: FontStyle.italic, fontSize: 15.5)),
            ),
          if (p.profile.bio.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(p.profile.bio, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RunaColors.muted, height: 1.4)),
            ),
          const SizedBox(height: 10),
          Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
            if (squad.isNotEmpty) _meta('🛡️ $squad'),
            if (p.card.canton.isNotEmpty) _meta('📍 ${p.card.canton}'),
            if (p.profile.role != null) _meta('🎯 ${p.profile.role}'),
            if (p.profile.rank != null) _meta('🏅 ${p.profile.rank}'),
            if (p.birthday.isNotEmpty) _meta('🎂 ${p.birthday}'),
            if (p.lastActive != null && !widget.isMe) _meta(_active(p.lastActive!)),
          ]),
          if (p.tiktok.isNotEmpty || p.instagram.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (p.tiktok.isNotEmpty) _network('TikTok', '@${p.tiktok}', Icons.music_note, 'https://www.tiktok.com/@${p.tiktok}'),
                if (p.tiktok.isNotEmpty && p.instagram.isNotEmpty) const SizedBox(width: 8),
                if (p.instagram.isNotEmpty) _network('Instagram', '@${p.instagram}', Icons.camera_alt_outlined, 'https://www.instagram.com/${p.instagram}'),
              ]),
            ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: RunaColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: RunaColors.gold.withOpacity(0.22)),
            ),
            child: Row(children: [
              _stat('${p.friends}', 'Amigos', onTap: _openFriends, key: const ValueKey('profile-friends-count')),
              _divider(),
              _stat('${p.posts}', 'Publicaciones', onTap: () => setState(() => _tab = 0)),
              _divider(),
              _stat('${p.stats['partidas'] ?? 0}', 'Partidas', onTap: () => setState(() => _tab = 2)),
              _divider(),
              _stat('${p.challengesWon}', 'Retos 🏆'),
            ]),
          ),
          if (widget.banner != null) Padding(padding: const EdgeInsets.only(top: 12), child: widget.banner!),
          const SizedBox(height: 12),
          if (widget.isMe)
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('edit-my-profile'),
                  onPressed: widget.onEdit,
                  icon: const Icon(CupertinoIcons.pencil),
                  label: const Text('Editar perfil'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () => openComposer(context),
                icon: const Icon(CupertinoIcons.add),
                label: const Text('Publicar'),
              ),
            ])
          else if (widget.actions != null)
            widget.actions!,
          if (p.badges.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 38,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final (icon, name) in p.badges)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: RunaColors.goldSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: RunaColors.gold.withOpacity(0.35))),
                    child: Text('$icon $name', style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
              ]),
            ),
          ],
          if (p.inCommon.isNotEmpty && !widget.isMe)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('En común: ${p.inCommon.take(4).join(' · ')}', textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.muted, fontSize: 13)),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    ]);
  }

  void _openRanking() async {
    try {
      final xp = await RunaScope.of(context).api.myXp(_token);
      if (mounted) pushPage(context, RankingPage(xp: xp));
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Widget _network(String name, String handle, IconData icon, String url) => InkWell(
        key: ValueKey('profile-$name'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => openPhotoDownload(url),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: RunaColors.gold.withOpacity(0.5)), color: RunaColors.card),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: RunaColors.gold),
            const SizedBox(width: 6),
            Text(handle, style: const TextStyle(color: RunaColors.text, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ]),
        ),
      );

  Widget _meta(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: RunaColors.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: RunaColors.line)),
        child: Text(text, style: const TextStyle(color: RunaColors.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  Widget _stat(String value, String label, {VoidCallback? onTap, Key? key}) => Expanded(
        child: InkWell(
          key: key,
          onTap: onTap,
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: RunaColors.text)),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: const TextStyle(color: RunaColors.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _divider() => Container(width: 1, height: 30, color: RunaColors.line);

  String _active(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 15) return '🟢 Activo ahora';
    if (diff.inHours < 24) return '🕒 Hace ${diff.inHours < 1 ? '${diff.inMinutes} min' : '${diff.inHours} h'}';
    return '🕒 Hace ${diff.inDays} d';
  }

  // --- Pestañas ---------------------------------------------------------------------------------------------------

  List<Widget> _tabContent() {
    switch (_tab) {
      case 0:
        return _postsTab();
      case 1:
        return _photosTab();
      case 2:
        return _statsTab();
      default:
        return _infoTab();
    }
  }

  List<Widget> _postsTab() {
    final posts = _posts;
    if (posts == null) return [const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())))];
    if (posts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(children: [
              const Text('🎮', style: TextStyle(fontSize: 44)),
              const SizedBox(height: 6),
              Text(widget.isMe ? 'Aún no publicas. Comparte tu mejor jugada.' : 'Aún no publica nada.', textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.muted)),
              if (widget.isMe) ...[
                const SizedBox(height: 12),
                FilledButton.icon(onPressed: () => openComposer(context), icon: const Icon(CupertinoIcons.add), label: const Text('Subir clip o foto')),
              ],
            ]),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.72),
          itemCount: posts.length,
          itemBuilder: (context, i) {
            final post = posts[i];
            return GestureDetector(
              onTap: () => pushPage(context, PostViewerPage(posts: posts, initial: i)),
              child: Stack(fit: StackFit.expand, children: [
                if (post.thumb != null)
                  Image(image: CachedNetworkImageProvider(post.thumb!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: RunaColors.card))
                else
                  Container(
                    decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff2a2110), RunaColors.card])),
                    padding: const EdgeInsets.all(8),
                    alignment: Alignment.center,
                    child: Text(post.text, maxLines: 6, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.text, fontSize: 12)),
                  ),
                if (post.isVideo) const Positioned(right: 6, top: 6, child: Icon(CupertinoIcons.play_fill, color: Colors.white, size: 18, shadows: [Shadow(blurRadius: 6)])),
                if (post.challengeTitle.isNotEmpty) const Positioned(left: 6, top: 6, child: Text('🏆', style: TextStyle(fontSize: 15))),
                Positioned(
                  left: 6,
                  bottom: 5,
                  child: Text('🔥 ${post.likes}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12, shadows: [Shadow(blurRadius: 5)])),
                ),
              ]),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _photosTab() {
    if (p.photos.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Text(widget.isMe ? 'Agrega fotos en «Editar perfil»: así te conocen en RUNA MATCH.' : 'Sin fotos de perfil.', textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.muted)),
          ),
        ),
      ];
    }
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ProfilePhotosStrip(photos: p.photos, canReact: p.canReact),
        ),
      ),
    ];
  }

  List<Widget> _statsTab() {
    final xp = XpInfo.fromJson(p.xpRaw);
    return [
      SliverToBoxAdapter(
        child: PageBody(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [RunaColors.ink, Color(0xff3a2a0c)]), borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('RUNA XP · Nivel ${xp.level} · ${xp.title}', style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('${xp.xp} XP · siguiente nivel en ${xp.next - xp.xp} XP', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                const SizedBox(height: 10),
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: xp.progress, minHeight: 8, backgroundColor: Colors.white12, valueColor: const AlwaysStoppedAnimation(RunaColors.gold))),
              ]),
            ),
            const SizedBox(height: 14),
            const SectionTitle(title: 'Estadísticas', accent: 'Runa Fire'),
            StatStrip(items: [
              ('Partidas', '${p.stats['partidas'] ?? 0}'),
              ('Bajas', '${p.stats['bajas'] ?? 0}'),
              ('Prom. bajas', '${p.stats['promedio_bajas'] ?? 0}'),
            ]),
            const SizedBox(height: 8),
            StatStrip(items: [
              ('Mejor partida', '${p.stats['mejor_partida'] ?? 0}'),
              ('Asistencias', '${p.stats['asistencias'] ?? 0}'),
              ('Daño', '${p.stats['dano'] ?? 0}'),
            ]),
            const SectionTitle(title: 'Sus', accent: 'escuadras'),
            if (p.squads.isEmpty) const Text('Aún no se inscribe con una escuadra.', style: TextStyle(color: RunaColors.muted)),
            for (final squad in p.squads)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: RunaColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: RunaColors.line)),
                child: Row(children: [
                  const Icon(CupertinoIcons.shield_lefthalf_fill, color: RunaColors.gold),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(squad.name, style: const TextStyle(fontWeight: FontWeight.w800, color: RunaColors.text)),
                      Text([squad.role, squad.tournament, squad.status].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(color: RunaColors.muted, fontSize: 12.5)),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ];
  }

  List<Widget> _infoTab() {
    final friends = _friends;
    return [
      SliverToBoxAdapter(
        child: PageBody(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!p.profile.isEmpty) SocialProfileSection(profile: p.profile, inCommon: widget.isMe ? const [] : p.inCommon),
            if (p.profile.isEmpty) Text(widget.isMe ? 'Completa tu perfil gamer en «Editar perfil».' : 'Aún no completa su perfil gamer.', style: const TextStyle(color: RunaColors.muted)),
            const SizedBox(height: 10),
            if (p.since != null) _infoRow(CupertinoIcons.calendar, 'En Runa Fire desde', _month(p.since!)),
            if (p.card.canton.isNotEmpty) _infoRow(CupertinoIcons.location_solid, 'Cantón', p.card.canton),
            if (p.birthday.isNotEmpty) _infoRow(CupertinoIcons.gift_fill, 'Cumpleaños', p.birthday),
            if (friends != null) ...[
              Row(children: [
                Expanded(child: SectionTitle(title: 'Amigos', accent: '${friends.$1}')),
                if (friends.$3.isNotEmpty) TextButton(onPressed: _openFriends, child: const Text('Ver todos')),
              ]),
              if (friends.$2 > 0 && !widget.isMe) Text('${friends.$2} en común contigo', style: const TextStyle(color: RunaColors.muted)),
              if (friends.$3.isNotEmpty)
                SizedBox(
                  height: 100,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final f in friends.$3.take(20))
                      GestureDetector(
                        onTap: () => openProfile(context, f),
                        child: SizedBox(
                          width: 76,
                          child: Column(children: [
                            const SizedBox(height: 8),
                            RunaAvatar(name: f.nickname, photo: f.photo, size: 56, ring: true),
                            const SizedBox(height: 4),
                            Text(f.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: RunaColors.text)),
                          ]),
                        ),
                      ),
                  ]),
                ),
            ],
          ]),
        ),
      ),
    ];
  }

  Widget _infoRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(icon, color: RunaColors.gold, size: 18),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(color: RunaColors.muted)),
          Expanded(child: Text(value, style: const TextStyle(color: RunaColors.text, fontWeight: FontWeight.w700))),
        ]),
      );

  static const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

  String _month(DateTime d) => '${_months[d.month - 1]} ${d.year}';
}

/// Pestañas fijas del perfil (se quedan arriba al hacer scroll).
class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader({required this.selected, required this.onSelect, required this.top});

  final int selected;
  final ValueChanged<int> onSelect;
  final double top;

  static const _tabs = [
    (CupertinoIcons.square_grid_2x2_fill, 'Publicaciones'),
    (CupertinoIcons.photo_fill, 'Fotos'),
    (CupertinoIcons.chart_bar_alt_fill, 'Estadísticas'),
    (CupertinoIcons.person_fill, 'Info'),
  ];

  @override
  double get minExtent => 52 + top;

  @override
  double get maxExtent => 52 + top;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final pinned = shrinkOffset > 0 || overlapsContent;
    return Container(
      color: RunaColors.paper,
      padding: EdgeInsets.only(top: pinned ? top : 0),
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 52,
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: RunaColors.line))),
        child: Row(children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: InkWell(
                key: ValueKey('profile-tab-$i'),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(i);
                },
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(_tabs[i].$1, size: 20, color: i == selected ? RunaColors.gold : RunaColors.muted),
                  const SizedBox(height: 2),
                  Text(_tabs[i].$2, maxLines: 1, overflow: TextOverflow.fade, softWrap: false,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: i == selected ? RunaColors.gold : RunaColors.muted)),
                  const SizedBox(height: 4),
                  AnimatedContainer(duration: const Duration(milliseconds: 200), height: 2.5, width: i == selected ? 36 : 0, color: RunaColors.gold),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabsHeader old) => old.selected != selected || old.top != top;
}

/// Mi perfil (pestaña Perfil): mismo diseño que el de los demás, con «Editar perfil», «Publicar» y ⚙️ Ajustes.
class MyGamerProfile extends StatefulWidget {
  const MyGamerProfile({super.key, required this.onSettings, this.banner});

  final VoidCallback onSettings;
  final Widget? banner;

  @override
  State<MyGamerProfile> createState() => _MyGamerProfileState();
}

class _MyGamerProfileState extends State<MyGamerProfile> {
  PublicPlayerProfile? _profile;
  String? _error;
  bool _started = false;
  int _version = 0;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final api = RunaScope.of(context).api;
    final token = _token;
    try {
      final me = await api.mySocialProfile(token);
      final profile = await api.playerProfile(token, me.myId);
      if (mounted) {
        setState(() {
          _profile = profile;
          _error = null;
          _version++;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    if (profile == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.muted)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Reintentar')),
                  TextButton(key: const ValueKey('profile-settings'), onPressed: widget.onSettings, child: const Text('Ajustes de la cuenta')),
                ]),
              ),
      );
    }
    return GamerProfileView(
      key: ValueKey('me-$_version'),
      profile: profile,
      isMe: true,
      banner: widget.banner,
      onSettings: widget.onSettings,
      onRefresh: _load,
      onEdit: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MySocialProfilePage()));
        await _load();
      },
    );
  }
}
