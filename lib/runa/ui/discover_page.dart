import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../app_state.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'friends_page.dart';
import 'premium.dart';
import 'widgets.dart';

/// «Descubrir» tipo Tinder: desliza a la derecha (❤️ me interesa) o a la izquierda (✕ pasar).
/// Si los dos se eligen hay match y quedan como amigos.
class DiscoverView extends StatefulWidget {
  const DiscoverView({super.key, this.onMatch});

  /// Se llama tras un match (para recargar la lista de amigos).
  final VoidCallback? onMatch;

  @override
  State<DiscoverView> createState() => _DiscoverViewState();
}

class _DiscoverViewState extends State<DiscoverView> {
  List<DiscoverCard>? _cards;
  String? _error;
  bool _started = false;
  Offset _drag = Offset.zero;
  int _photo = 0;
  bool _lookingNow = false;
  DiscoverPrefs _prefs = const DiscoverPrefs();

  /// Última tarjeta descartada (para «deshacer»).
  DiscoverCard? _last;

  /// Modo citas: solo si soy mayor de 18 y lo activé en mi perfil gamer.
  bool _canDate = false;
  bool _dating = false;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = RunaScope.of(context).api;
      final cards = _dating ? await api.discoverDating(_token) : await api.discover(_token);
      final prefs = await api.discoverPrefs(_token);
      try {
        final me = (await api.mySocialProfile(_token)).profile;
        _canDate = kDatingFeature && me.canDate && (me.datingEnabled ?? false);
        if (!_canDate) _dating = false;
      } on RunaApiException {
        // Sin perfil: sigue en modo gamer.
      }
      if (mounted) {
        setState(() {
          _cards = cards;
          _prefs = prefs;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _decide(bool interested, {bool superLike = false}) async {
    final cards = _cards;
    if (cards == null || cards.isEmpty) return;
    final current = cards.first;
    HapticFeedback.mediumImpact();
    setState(() {
      _last = current;
      cards.removeAt(0);
      _drag = Offset.zero;
      _photo = 0;
    });
    try {
      final match = await RunaScope.of(context).api.swipe(_token, current.card.id, interested: interested, superLike: superLike);
      if (superLike && mounted) showRunaSnack(context, '⭐ Le avisamos a ${current.card.nickname} de tu súper interés.');
      if (match && mounted) {
        widget.onMatch?.call();
        unawaited(RunaScope.of(context).refreshActivity());
        await showDialog<void>(context: context, builder: (_) => _MatchDialog(card: current.card));
      }
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
    if (mounted && (_cards?.length ?? 0) < 3) unawaited(_refill());
  }

  Future<void> _undo() async {
    final last = _last;
    if (last == null) return;
    try {
      await RunaScope.of(context).api.undoSwipe(_token);
      HapticFeedback.selectionClick();
      if (!mounted) return;
      setState(() {
        _cards = [last, ...?_cards?.where((c) => c.card.id != last.card.id)];
        _last = null;
        _drag = Offset.zero;
        _photo = 0;
      });
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _refill() async {
    try {
      final api = RunaScope.of(context).api;
      final more = _dating ? await api.discoverDating(_token) : await api.discover(_token);
      if (!mounted) return;
      setState(() {
        final ids = {for (final c in _cards ?? const <DiscoverCard>[]) c.card.id};
        _cards = [...?_cards, ...more.where((c) => !ids.contains(c.card.id))];
      });
    } on RunaApiException {
      // Se reintenta al siguiente deslizamiento.
    }
  }

  Future<void> _toggleLookingNow() async {
    try {
      final active = await RunaScope.of(context).api.setLookingNow(_token, !_lookingNow);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => _lookingNow = active);
      showRunaSnack(context, active ? '🟢 Saldrás primero en RUNA MATCH y en «Sugeridos para tu escuadra» por 2 horas.' : 'Listo, ya no estás buscando escuadra.');
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _shareLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw const RunaApiException('Activa la ubicación del teléfono.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw const RunaApiException('Permite la ubicación para ver jugadores cerca de ti.');
      }
      final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.low, timeLimit: const Duration(seconds: 20));
      if (!mounted) return;
      await RunaScope.of(context).api.shareApproxLocation(_token, position.latitude, position.longitude);
      if (!mounted) return;
      showRunaSnack(context, '📍 Listo: verás primero a los jugadores cerca de ti. Nadie ve tu ubicación, solo «a menos de 5 km».');
      await _load();
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } catch (_) {
      if (mounted) showRunaSnack(context, 'No pudimos leer tu ubicación. Inténtalo de nuevo.', error: true);
    }
  }

  Future<void> _openFilters() async {
    final next = await showModalBottomSheet<DiscoverPrefs>(context: context, isScrollControlled: true, builder: (_) => _PrefsSheet(prefs: _prefs));
    if (next == null || !mounted) return;
    try {
      final saved = await RunaScope.of(context).api.saveDiscoverPrefs(_token, next);
      if (!mounted) return;
      setState(() => _prefs = saved);
      await _load();
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Widget _toolbar() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(children: [
          FilterChip(
            key: const ValueKey('looking-now'),
            selected: _lookingNow,
            onSelected: (_) => _toggleLookingNow(),
            avatar: Text(_lookingNow ? '🟢' : '⚪'),
            label: const Text('Busco escuadra ya'),
          ),
          const SizedBox(width: 8),
          ActionChip(avatar: const Icon(CupertinoIcons.location_solid, size: 18), label: const Text('Cerca de mí'), onPressed: _shareLocation),
          const SizedBox(width: 8),
          ActionChip(
            key: const ValueKey('discover-filters'),
            avatar: const Icon(CupertinoIcons.slider_horizontal_3, size: 18),
            label: Text(_prefs.activeCount > 0 ? 'Filtros (${_prefs.activeCount})' : 'Filtros'),
            onPressed: _openFilters,
          ),
          if (_canDate) ...[
            const SizedBox(width: 8),
            FilterChip(
              key: const ValueKey('dating-chip'),
              selected: _dating,
              selectedColor: const Color(0xffffd6e0),
              avatar: const Text('💘'),
              label: const Text('Citas +18'),
              onSelected: (on) {
                setState(() {
                  _dating = on;
                  _cards = null;
                });
                _load();
              },
            ),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final Widget body;
    if (_error != null && cards == null) {
      body = Center(child: Padding(padding: const EdgeInsets.all(24), child: NoticeBox(icon: CupertinoIcons.wifi_exclamationmark, title: 'Sin conexión', message: _error!)));
    } else if (cards == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (cards.isEmpty) {
      body = PageBody(
        child: EmptyState(
          icon: CupertinoIcons.sparkles,
          title: _prefs.activeCount > 0 ? 'Nadie con esos filtros' : 'Ya viste a todos',
          message: _prefs.activeCount > 0 ? 'Prueba con menos filtros o una distancia mayor.' : 'Vuelve más tarde: cada día se unen nuevos jugadores a Runa Fire.',
          actionLabel: _prefs.activeCount > 0 ? 'Cambiar filtros' : 'Buscar de nuevo',
          onAction: _prefs.activeCount > 0 ? _openFilters : _load,
        ),
      );
    } else {
      body = _deck(cards);
    }
    return Column(children: [_toolbar(), Expanded(child: body)]);
  }

  Widget _deck(List<DiscoverCard> cards) {
    final width = MediaQuery.sizeOf(context).width;
    final top = cards.first;
    return Column(children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Stack(children: [
            if (cards.length > 1) Positioned.fill(child: Transform.scale(scale: 0.95, child: _Card(data: cards[1], photo: 0))),
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('discover-card'),
                onPanUpdate: (d) => setState(() => _drag += d.delta),
                onPanEnd: (_) {
                  if (_drag.dx > width * 0.25) {
                    _decide(true);
                  } else if (_drag.dx < -width * 0.25) {
                    _decide(false);
                  } else if (_drag.dy < -140) {
                    // Deslizar hacia arriba: perfil completo.
                    setState(() => _drag = Offset.zero);
                    pushPage(context, PlayerProfilePage(playerId: top.card.id));
                  } else {
                    setState(() => _drag = Offset.zero);
                  }
                },
                onTapUp: (details) {
                  // Tocar a la izquierda/derecha cambia de foto (como en Tinder).
                  if (top.photos.length < 2) return;
                  setState(() => _photo = details.localPosition.dx > width / 2 ? (_photo + 1) % top.photos.length : (_photo - 1 + top.photos.length) % top.photos.length);
                },
                child: Transform.translate(
                  offset: _drag,
                  child: Transform.rotate(
                    angle: _drag.dx / width * 0.35,
                    child: Stack(children: [
                      Positioned.fill(child: _Card(data: top, photo: _photo)),
                      if (_drag.dx.abs() > 20)
                        Positioned(
                          top: 40,
                          left: _drag.dx > 0 ? 24 : null,
                          right: _drag.dx < 0 ? 24 : null,
                          child: Transform.rotate(
                            angle: _drag.dx > 0 ? -0.3 : 0.3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                border: Border.all(color: _drag.dx > 0 ? const Color(0xff7bd389) : const Color(0xffff6b6b), width: 4),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(_drag.dx > 0 ? 'ME INTERESA' : 'PASO',
                                  style: TextStyle(color: _drag.dx > 0 ? const Color(0xff7bd389) : const Color(0xffff6b6b), fontWeight: FontWeight.w900, fontSize: 26)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 110, top: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _RoundButton(key: const ValueKey('discover-undo'), icon: CupertinoIcons.arrow_uturn_left, color: const Color(0xffffb020), small: true, onTap: _last == null ? null : _undo),
          const SizedBox(width: 12),
          _RoundButton(key: const ValueKey('discover-pass'), icon: CupertinoIcons.xmark, color: const Color(0xffff6b6b), onTap: () => _decide(false)),
          const SizedBox(width: 12),
          _RoundButton(key: const ValueKey('discover-super'), icon: CupertinoIcons.star_fill, color: const Color(0xff4fc3f7), small: true, onTap: () => _decide(true, superLike: true)),
          const SizedBox(width: 12),
          _RoundButton(key: const ValueKey('discover-like'), icon: CupertinoIcons.heart_fill, color: const Color(0xff7bd389), onTap: () => _decide(true)),
          const SizedBox(width: 12),
          _RoundButton(icon: CupertinoIcons.person_crop_circle, color: RunaColors.goldText, small: true, onTap: () => pushPage(context, PlayerProfilePage(playerId: top.card.id))),
        ]),
      ),
    ]);
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.data, required this.photo});

  final DiscoverCard data;
  final int photo;

  @override
  Widget build(BuildContext context) {
    final photos = data.photos;
    final image = photos.isNotEmpty ? photos[photo.clamp(0, photos.length - 1)].url : (data.card.photo ?? '');
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: DecoratedBox(
        decoration: const BoxDecoration(color: RunaColors.ink, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, 10))]),
        child: Stack(fit: StackFit.expand, children: [
          if (image.isNotEmpty)
            Image(image: CachedNetworkImageProvider(image), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const _Placeholder())
          else
            const _Placeholder(),
          if (photos.length > 1)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(children: [
                for (var i = 0; i < photos.length; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(color: i == photo ? Colors.white : Colors.white38, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
              ]),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xe6000000)])),
          ),
          if (data.compatibility > 0)
            Positioned(
              top: 22,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(gradient: RunaColors.goldGradient, borderRadius: BorderRadius.circular(30), boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10)]),
                child: Text('${data.compatibility}% compatible', style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w900, fontSize: 14)),
              ),
            ),
          if (data.profile.lookingNow)
            Positioned(
              top: 22,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xff16a34a), borderRadius: BorderRadius.circular(30)),
                child: const Text('🟢 Busca escuadra ahora', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
              ),
            ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(data.card.nickname, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.5))),
                if (data.card.verified) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(CupertinoIcons.checkmark_seal_fill, color: Color(0xff4fc3f7), size: 24)),
              ]),
              if (data.profile.status.isNotEmpty) Text('“${data.profile.status}”', style: const TextStyle(color: Color(0xffffd56a), fontSize: 14, fontStyle: FontStyle.italic)),
              if (data.card.squad.isNotEmpty || data.card.canton.isNotEmpty || data.distance != null)
                Text(
                    [
                      if (data.card.squad.isNotEmpty) '🛡️ ${data.card.squad}',
                      if (data.distance != null) '📍 ${data.distance}' else if (data.card.canton.isNotEmpty) '📍 ${data.card.canton}',
                    ].join('   '),
                    style: const TextStyle(color: Colors.white70, fontSize: 15)),
              if (data.profile.bio.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(data.profile.bio, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.35)),
                ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final tag in data.profile.gamerTags.take(3)) _Chip(tag),
                _Chip('🎮 ${data.stats['partidas'] ?? 0} partidas'),
                _Chip('💀 ${data.stats['bajas'] ?? 0} bajas'),
              ]),
              if (data.reasons.isNotEmpty || data.inCommon.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final item in (data.reasons.isNotEmpty ? data.reasons : data.inCommon).take(4))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(gradient: RunaColors.goldGradient, borderRadius: BorderRadius.circular(20)),
                        child: Text(item, style: const TextStyle(color: RunaColors.ink, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff3b2a08), RunaColors.ink])),
        alignment: Alignment.center,
        child: Image.asset(kRunaEmblem, width: 120, height: 120),
      );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.color, required this.onTap, this.small = false});

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final size = small ? 48.0 : 62.0;
    return Material(
      color: RunaColors.card,
      shape: const CircleBorder(),
      elevation: 6,
      shadowColor: color.withOpacity(0.4),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Icon(icon, color: color, size: size * 0.45)),
      ),
    );
  }
}

class _MatchDialog extends StatelessWidget {
  const _MatchDialog({required this.card});

  final FriendCard card;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: RunaColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('¡ES UN MATCH!', style: TextStyle(color: RunaColors.gold, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          Text('Tú y ${card.nickname} se eligieron. Ya son amigos.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 18),
          CircleAvatar(
            radius: 48,
            backgroundColor: RunaColors.gold,
            backgroundImage: card.photo != null ? CachedNetworkImageProvider(card.photo!) : null,
            child: card.photo == null ? Text(card.nickname.isEmpty ? '?' : card.nickname.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 34, color: RunaColors.ink)) : null,
          ),
          const SizedBox(height: 20),
          GradientButton(
            label: 'Enviar mensaje',
            leading: const Icon(CupertinoIcons.chat_bubble_2_fill, color: Colors.white),
            onPressed: () {
              Navigator.pop(context);
              pushPage(context, DirectChatPage(friend: card));
            },
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Seguir descubriendo', style: TextStyle(color: RunaColors.gold))),
        ]),
      ),
    );
  }
}

/// Fotos del perfil de un jugador en carrusel; si son amigos se puede reaccionar (❤️ 😂 🔥…).
class ProfilePhotosStrip extends StatefulWidget {
  const ProfilePhotosStrip({super.key, required this.photos, required this.canReact});

  final List<ProfilePhoto> photos;
  final bool canReact;

  @override
  State<ProfilePhotosStrip> createState() => _ProfilePhotosStripState();
}

class _ProfilePhotosStripState extends State<ProfilePhotosStrip> {
  late List<ProfilePhoto> _photos = widget.photos;
  int _index = 0;
  bool _picker = false;

  @override
  void didUpdateWidget(covariant ProfilePhotosStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photos != widget.photos) _photos = widget.photos;
  }

  Future<void> _react(String type) async {
    final state = RunaScope.of(context);
    final photo = _photos[_index];
    setState(() => _picker = false);
    HapticFeedback.selectionClick();
    try {
      final updated = await state.api.reactToProfilePhoto(state.account.session?.apiToken ?? '', photo.id, photo.reactions.mine == type ? null : type);
      if (mounted) setState(() => _photos = [for (final p in _photos) p.id == updated.id ? updated : p]);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_photos.isEmpty) return const SizedBox.shrink();
    final photo = _photos[_index.clamp(0, _photos.length - 1)];
    final mine = photo.reactions.mine;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(
        aspectRatio: 4 / 5,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: PageView.builder(
            itemCount: _photos.length,
            onPageChanged: (i) => setState(() {
              _index = i;
              _picker = false;
            }),
            itemBuilder: (_, i) => Image(image: CachedNetworkImageProvider(_photos[i].url), fit: BoxFit.cover),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        if (_photos.length > 1) Text('${_index + 1}/${_photos.length}', style: const TextStyle(color: RunaColors.muted)),
        const Spacer(),
        if (photo.reactions.total > 0) Text('${photo.reactions.top.join()} ${photo.reactions.total}', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        if (widget.canReact)
          OutlinedButton(
            key: const ValueKey('profile-photo-react'),
            onPressed: () => setState(() => _picker = !_picker),
            child: Text(mine != null ? '${PhotoReactions.types[mine]} ${PhotoReactions.labels[mine]}' : '👍 Reaccionar'),
          ),
      ]),
      if (_picker)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
            for (final entry in PhotoReactions.types.entries)
              Tooltip(
                message: PhotoReactions.labels[entry.key] ?? entry.key,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _react(entry.key),
                  child: Padding(padding: const EdgeInsets.all(6), child: Text(entry.value, style: TextStyle(fontSize: mine == entry.key ? 32 : 26))),
                ),
              ),
          ]),
        ),
      if (!widget.canReact)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('Cuando sean amigos podrás reaccionar a sus fotos.', textAlign: TextAlign.end, style: TextStyle(color: RunaColors.muted, fontSize: 12.5)),
        ),
    ]);
  }
}


/// Filtros de RUNA MATCH: distancia, cantón, rango, qué buscan, roles, solo con fotos y solo verificados.
class _PrefsSheet extends StatefulWidget {
  const _PrefsSheet({required this.prefs});

  final DiscoverPrefs prefs;

  @override
  State<_PrefsSheet> createState() => _PrefsSheetState();
}

class _PrefsSheetState extends State<_PrefsSheet> {
  static const _ranks = ['Bronce', 'Plata', 'Oro', 'Platino', 'Diamante', 'Heroico', 'Gran Maestro'];
  static const _roles = ['Rusher', 'Sniper', 'Soporte', 'IGL / Capitán', 'Granadero', 'Flanker', 'Todo terreno'];
  static const _looking = [('amigos', '🤝 Amigos'), ('escuadra', '🛡️ Escuadra'), ('competir', '🏆 Competir'), ('entrenar', '🎯 Entrenar'), ('charlar', '💬 Charlar'), ('streaming', '📺 Streams')];

  late int? _km = widget.prefs.maxKm;
  late bool _canton = widget.prefs.sameCanton;
  late String? _min = widget.prefs.rankMin;
  late String? _max = widget.prefs.rankMax;
  late final Set<String> _lookingFor = {...widget.prefs.lookingFor};
  late final Set<String> _roleSet = {...widget.prefs.roles};
  late bool _photos = widget.prefs.withPhotos;
  late bool _verified = widget.prefs.verifiedOnly;

  @override
  Widget build(BuildContext context) {
    Widget title(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800)));
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: [
          Row(children: [
            const Expanded(child: Text('Filtros de RUNA MATCH', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
            TextButton(onPressed: () => Navigator.pop(context, const DiscoverPrefs()), child: const Text('Quitar todos')),
          ]),
          title('Distancia (si compartiste tu ubicación)'),
          Wrap(spacing: 8, children: [
            for (final km in const <int?>[null, 5, 15, 40, 100])
              ChoiceChip(label: Text(km == null ? 'Sin límite' : '$km km'), selected: _km == km, onSelected: (_) => setState(() => _km = km)),
          ]),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _canton, onChanged: (v) => setState(() => _canton = v), title: const Text('Solo de mi cantón')),
          title('Rango'),
          Row(children: [
            Expanded(child: _rank('Desde', _min, (v) => setState(() => _min = v))),
            const SizedBox(width: 10),
            Expanded(child: _rank('Hasta', _max, (v) => setState(() => _max = v))),
          ]),
          title('Que busquen'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (key, label) in _looking)
              FilterChip(label: Text(label), selected: _lookingFor.contains(key), onSelected: (on) => setState(() => on ? _lookingFor.add(key) : _lookingFor.remove(key))),
          ]),
          title('Roles que me interesan'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final role in _roles) FilterChip(label: Text(role), selected: _roleSet.contains(role), onSelected: (on) => setState(() => on ? _roleSet.add(role) : _roleSet.remove(role))),
          ]),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _photos, onChanged: (v) => setState(() => _photos = v), title: const Text('Solo con fotos')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _verified, onChanged: (v) => setState(() => _verified = v), title: const Text('Solo verificados ✅'), subtitle: const Text('Ya jugaron un torneo Runa Fire')),
          const SizedBox(height: 12),
          GradientButton(
            key: const ValueKey('apply-filters'),
            label: 'Aplicar filtros',
            onPressed: () => Navigator.pop(
              context,
              DiscoverPrefs(
                maxKm: _km,
                sameCanton: _canton,
                rankMin: _min,
                rankMax: _max,
                lookingFor: _lookingFor.toList(),
                roles: _roleSet.toList(),
                withPhotos: _photos,
                verifiedOnly: _verified,
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _rank(String label, String? value, ValueChanged<String?> onChanged) => DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem<String>(value: null, child: Text('Cualquiera')),
          for (final r in _ranks) DropdownMenuItem(value: r, child: Text(r)),
        ],
        onChanged: onChanged,
      );
}
