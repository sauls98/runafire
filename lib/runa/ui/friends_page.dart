import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'gamer_profile.dart';
import 'login_page.dart';
import 'player_photo.dart';
import 'premium.dart';
import 'social_plus.dart';
import 'social_profile_page.dart';
import 'voice_notes.dart';
import 'widgets.dart';

/// Pestaña «Amigos»: mini red social de los jugadores (solicitudes, amigos, perfiles y mensajes).
/// Los mensajes los modera la organización desde el panel.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  FriendsOverview? _data;
  String? _error;
  bool _started = false;
  int _lastBadge = -1;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = RunaScope.of(context);
    // Si llega una solicitud o un mensaje nuevo (sondeo de actividad), se recarga la lista.
    if (_started && state.activity.friendsBadge != _lastBadge) unawaited(_load());
    _lastBadge = state.activity.friendsBadge;
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    if (_token.isEmpty) return;
    try {
      final data = await RunaScope.of(context).api.friends(_token);
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _act(Future<String?> Function() action) async {
    try {
      final message = await action();
      HapticFeedback.mediumImpact();
      if (mounted && (message ?? '').isNotEmpty) showRunaSnack(context, message!);
      await _load();
      if (mounted) unawaited(RunaScope.of(context).refreshActivity());
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final api = state.api;
    final data = _data;
    final signedIn = _token.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('AMIGOS')),
      body: !signedIn
          ? PageBody(
              child: EmptyState(
                icon: CupertinoIcons.person_2,
                title: 'Tu red de jugadores',
                message: 'Ingresa con Gmail para agregar amigos de otras escuadras, ver sus perfiles y conversar.',
                actionLabel: 'Ingresar',
                onAction: () => pushPage(context, const LoginPage()),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('my-social-profile'),
                        onPressed: () => pushPage(context, const MySocialProfilePage()),
                        icon: const Icon(CupertinoIcons.person_crop_circle_fill),
                        label: const Text('Editar mi perfil'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('friends-search'),
                        onPressed: () async {
                          await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const PlayerSearchSheet());
                          await _load();
                        },
                        icon: const Icon(CupertinoIcons.person_add),
                        label: const Text('Agregar amigos'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  if (_error != null && data == null) NoticeBox(icon: CupertinoIcons.wifi_exclamationmark, title: 'Sin conexión', message: _error!),
                  if (data == null && _error == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                  if (data != null) ...[
                    if (data.received.isNotEmpty) ...[
                      SectionTitle(title: 'Solicitudes', accent: '${data.received.length}'),
                      for (final card in data.received)
                        _PersonTile(
                          card: card,
                          subtitle: 'Quiere ser tu amigo',
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              tooltip: 'Rechazar',
                              icon: const Icon(CupertinoIcons.xmark_circle, color: RunaColors.muted),
                              onPressed: () => _act(() => api.respondFriendRequest(_token, card.requestId, accept: false)),
                            ),
                            FilledButton(
                              onPressed: () => _act(() => api.respondFriendRequest(_token, card.requestId, accept: true)),
                              child: const Text('Aceptar'),
                            ),
                          ]),
                        ),
                    ],
                    SectionTitle(title: 'Mis', accent: 'amigos'),
                    if (data.friends.isEmpty)
                      Panel(
                        accent: false,
                        child: Column(children: [
                          const Icon(CupertinoIcons.person_2_fill, color: RunaColors.gold, size: 40),
                          const SizedBox(height: 8),
                          const Text('Aún no tienes amigos agregados.', textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          GradientButton(
                            label: 'Agregar amigos',
                            leading: const Icon(CupertinoIcons.search, color: Colors.white),
                            onPressed: () async {
                              await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const PlayerSearchSheet());
                              await _load();
                            },
                          ),
                        ]),
                      ),
                    for (final card in data.friends)
                      _PersonTile(
                        card: card,
                        subtitle: [if (card.squad.isNotEmpty) card.squad, if (card.canton.isNotEmpty) card.canton].join(' · '),
                        badge: card.unread,
                        onTap: () async {
                          await pushPage(context, DirectChatPage(friend: card));
                          await _load();
                        },
                        trailing: IconButton(
                          tooltip: 'Ver perfil',
                          icon: const Icon(CupertinoIcons.person_crop_circle, color: RunaColors.goldText),
                          onPressed: () async {
                            await pushPage(context, PlayerProfilePage(playerId: card.id));
                            await _load();
                          },
                        ),
                      ),
                    if (data.sent.isNotEmpty) ...[
                      const SectionTitle(title: 'Solicitudes', accent: 'enviadas'),
                      for (final card in data.sent)
                        _PersonTile(
                          card: card,
                          subtitle: 'Esperando respuesta',
                          trailing: TextButton(
                            onPressed: () => _act(() async {
                              await api.removeFriend(_token, card.id);
                              return 'Solicitud cancelada.';
                            }),
                            child: const Text('Cancelar'),
                          ),
                        ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.photo, this.size = 46});

  final String name;
  final String? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty ? '?' : name.trim().substring(0, name.trim().length >= 2 ? 2 : 1).toUpperCase();
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RunaColors.goldGradient),
      child: ClipOval(
        child: photo != null
            ? Image(image: CachedNetworkImageProvider(photo!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initials(initials))
            : _initials(initials),
      ),
    );
  }

  Widget _initials(String text) => Container(
        color: RunaColors.ink,
        alignment: Alignment.center,
        child: Text(text, style: TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w800, fontSize: size * 0.32)),
      );
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.card, this.subtitle = '', this.trailing, this.onTap, this.badge = 0});

  final FriendCard card;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        accent: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: onTap ?? () => pushPage(context, PlayerProfilePage(playerId: card.id)),
        child: Row(children: [
          Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            child: _Avatar(name: card.nickname, photo: card.photo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(card.nickname, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RunaColors.muted, fontSize: 13)),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}

/// Abre el buscador para agregar amigos a mano (nombre, apodo o ID de Free Fire).
Future<void> showAddFriends(BuildContext context) =>
    showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const PlayerSearchSheet());

/// Buscar jugadores de la app por nombre, apodo o ID de Free Fire: abrir su perfil o enviarle solicitud de amistad.
class PlayerSearchSheet extends StatefulWidget {
  const PlayerSearchSheet({super.key});

  @override
  State<PlayerSearchSheet> createState() => _PlayerSearchSheetState();
}

class _PlayerSearchSheetState extends State<PlayerSearchSheet> {
  /// Jugadores a los que ya se envió solicitud desde este buscador.
  final Set<int> _sent = {};
  final Set<int> _sending = {};

  Future<void> _add(PlayerHit hit) async {
    final state = RunaScope.of(context);
    setState(() => _sending.add(hit.id));
    try {
      final message = await state.api.sendFriendRequest(state.account.session?.apiToken ?? '', hit.id);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => _sent.add(hit.id));
      showRunaSnack(context, message);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _sending.remove(hit.id));
    }
  }

  final _query = TextEditingController();
  Timer? _debounce;
  List<PlayerHit> _results = const [];
  String? _message = 'Escribe al menos 3 letras del nombre, el apodo o el ID de Free Fire.';

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _search(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final text = value.trim();
      if (text.length < 3) {
        setState(() => _results = const []);
        return;
      }
      final state = RunaScope.of(context);
      try {
        final result = await state.api.searchPlayers(state.account.session?.apiToken ?? '', text);
        if (!mounted) return;
        setState(() {
          _results = result.players;
          _message = result.players.isEmpty ? 'No encontramos jugadores de la app con ese nombre, apodo o ID.' : null;
        });
      } on RunaApiException catch (error) {
        if (mounted) setState(() => _message = error.message);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.75,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Agregar amigos', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              TextField(
                controller: _query,
                autofocus: true,
                onChanged: _search,
                decoration: const InputDecoration(prefixIcon: Icon(CupertinoIcons.search), hintText: 'Nombre, apodo o ID de Free Fire'),
              ),
              if (_message != null) Padding(padding: const EdgeInsets.all(10), child: Text(_message!, style: const TextStyle(color: RunaColors.muted))),
              Expanded(
                child: ListView(children: [
                  for (final hit in _results)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: _Avatar(name: hit.nickname, photo: hit.photo, size: 42),
                      title: Text(hit.nickname, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text([hit.uid, hit.canton].where((s) => s.isNotEmpty).join(' · ')),
                      trailing: _sent.contains(hit.id)
                          ? const Chip(label: Text('Enviada'), visualDensity: VisualDensity.compact)
                          : FilledButton.icon(
                              key: ValueKey('add-friend-${hit.id}'),
                              onPressed: _sending.contains(hit.id) ? null : () => _add(hit),
                              icon: const Icon(CupertinoIcons.person_add, size: 18),
                              label: const Text('Agregar'),
                            ),
                      onTap: () => pushPage(context, PlayerProfilePage(playerId: hit.id)),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Perfil de un jugador: escuadras, estadísticas del juego en Runa Fire y acciones de amistad.
class PlayerProfilePage extends StatefulWidget {
  const PlayerProfilePage({super.key, required this.playerId});

  final int playerId;

  @override
  State<PlayerProfilePage> createState() => _PlayerProfilePageState();
}

class _PlayerProfilePageState extends State<PlayerProfilePage> {
  PublicPlayerProfile? _profile;
  String? _error;
  bool _busy = false;
  bool _started = false;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await RunaScope.of(context).api.playerProfile(_token, widget.playerId);
      if (mounted) setState(() => _profile = profile);
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _act(Future<String?> Function() action) async {
    setState(() => _busy = true);
    try {
      final message = await action();
      HapticFeedback.mediumImpact();
      if (mounted && (message ?? '').isNotEmpty) showRunaSnack(context, message!);
      await _load();
      if (mounted) unawaited(RunaScope.of(context).refreshActivity());
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = RunaScope.of(context).api;
    final profile = _profile;
    return Scaffold(
      backgroundColor: RunaColors.paper,
      body: profile == null
          ? Center(child: _error != null ? Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)) : const CircularProgressIndicator())
          : GamerProfileView(
              key: ValueKey('profile-${profile.card.id}-${profile.relation}'),
              profile: profile,
              isMe: profile.relation == 'yo',
              onRefresh: _load,
              actions: profile.relation == 'yo' ? null : _actions(api, profile),
              menu: profile.relation == 'yo'
                  ? null
                  : PopupMenuButton<String>(
                      key: const ValueKey('profile-safety-menu'),
                      icon: const Icon(CupertinoIcons.ellipsis_vertical, color: Colors.white),
                      onSelected: (action) => action == 'report' ? _report(profile) : _block(profile),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'report', child: Text('🚩 Reportar perfil')),
                        PopupMenuItem(value: 'block', child: Text('⛔ Bloquear')),
                      ],
                    ),
            ),
    );
  }

  Widget _count(String value, String label) => Column(children: [
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: RunaColors.muted, fontSize: 12.5)),
      ]);

  static const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

  String _month(DateTime d) => '${_months[d.month - 1]} ${d.year}';

  String _active(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 15) return '🟢 Activo ahora';
    if (diff.inHours < 24) return '🕒 Activo hace ${diff.inHours < 1 ? '${diff.inMinutes} min' : '${diff.inHours} h'}';
    return '🕒 Activo hace ${diff.inDays} d';
  }

  Future<void> _block(PublicPlayerProfile profile) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Bloquear a ${profile.card.nickname}?'),
        content: const Text('Ya no se verán en Match ni en búsquedas, no podrán escribirse y se quita la amistad.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bloquear')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final message = await RunaScope.of(context).api.blockPlayer(_token, profile.card.id);
      if (!mounted) return;
      showRunaSnack(context, message);
      Navigator.of(context).pop();
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _report(PublicPlayerProfile profile) async {
    String reason = kReportReasons.first.$1;
    bool alsoBlock = true;
    final details = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Reportar a ${profile.card.nickname}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (key, label) in kReportReasons)
                RadioListTile<String>(contentPadding: EdgeInsets.zero, dense: true, value: key, groupValue: reason, title: Text(label), onChanged: (v) => setLocal(() => reason = v ?? reason)),
              TextField(controller: details, maxLength: 500, maxLines: 2, decoration: const InputDecoration(labelText: 'Detalle (opcional)')),
              CheckboxListTile(contentPadding: EdgeInsets.zero, value: alsoBlock, onChanged: (v) => setLocal(() => alsoBlock = v ?? true), title: const Text('Bloquear también')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enviar reporte')),
          ],
        ),
      ),
    );
    final text = details.text;
    details.dispose();
    if (ok != true || !mounted) return;
    try {
      final message = await RunaScope.of(context).api.reportPlayer(_token, profile.card.id, reason: reason, details: text, block: alsoBlock);
      if (!mounted) return;
      showRunaSnack(context, message);
      if (alsoBlock) Navigator.of(context).pop();
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Widget _messageButton(PublicPlayerProfile profile) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey('profile-message'),
          onPressed: () => pushPage(context, DirectChatPage(friend: profile.card)),
          icon: const Icon(CupertinoIcons.chat_bubble_text),
          label: const Text('Enviar mensaje'),
        ),
      );

  Widget _actions(RunaApi api, PublicPlayerProfile profile) {
    final id = profile.card.id;
    switch (profile.relation) {
      case 'amigo':
        return Row(children: [
          Expanded(
            child: GradientButton(
              label: 'Mensaje',
              leading: const Icon(CupertinoIcons.chat_bubble_2_fill, color: Colors.white),
              onPressed: () => pushPage(context, DirectChatPage(friend: profile.card)),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _act(() async {
                      await api.removeFriend(_token, id);
                      return 'Ya no son amigos.';
                    }),
            child: const Text('Eliminar'),
          ),
        ]);
      case 'enviada':
        return Column(children: [
          OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _act(() async {
                    await api.removeFriend(_token, id);
                    return 'Solicitud cancelada.';
                  }),
          icon: const Icon(CupertinoIcons.clock),
          label: const Text('Solicitud enviada · Cancelar'),
          ),
          const SizedBox(height: 8),
          _messageButton(profile),
        ]);
      case 'recibida':
        return GradientButton(
          label: 'Aceptar solicitud',
          busy: _busy,
          leading: const Icon(CupertinoIcons.person_badge_plus_fill, color: Colors.white),
          onPressed: () => _act(() => api.respondFriendRequest(_token, profile.requestId, accept: true)),
        );
      default:
        return Column(children: [
          GradientButton(
            label: 'Agregar a mis amigos',
            busy: _busy,
            leading: const Icon(CupertinoIcons.person_add_solid, color: Colors.white),
            onPressed: () => _act(() => api.sendFriendRequest(_token, id)),
          ),
          const SizedBox(height: 8),
          _messageButton(profile),
        ]);
    }
  }
}

/// Espera entre consultas de un chat abierto: 2 s mientras hay movimiento y se alarga hasta 10 s si nadie escribe
/// (ahorra batería, datos y carga del servidor).
Duration chatPollDelay(int idleRounds) => Duration(seconds: idleRounds < 5 ? 2 : (idleRounds < 15 ? 4 : 10));

/// Conversación con un amigo: se actualiza sola mientras está abierta (más seguido si hay movimiento), muestra
/// «escribiendo…», «visto» y fotos. Mantén presionado un mensaje para reportarlo a la organización.
class DirectChatPage extends StatefulWidget {
  const DirectChatPage({super.key, required this.friend});

  final FriendCard friend;

  @override
  State<DirectChatPage> createState() => _DirectChatPageState();
}

class _DirectChatPageState extends State<DirectChatPage> {
  final _input = TextEditingController();
  final List<DirectMessage> _messages = [];
  Timer? _poll;
  bool _loading = false;
  bool _started = false;
  bool _loaded = false;
  bool _typing = false;
  bool _sendingPhoto = false;
  bool _sendingVoice = false;
  final _voice = VoiceRecorder();
  Timer? _voiceTimer;
  int _voiceSeconds = 0;
  int _idle = 0;
  DateTime _typingSent = DateTime.fromMillisecondsSinceEpoch(0);
  String? _error;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _input.addListener(_onTyping);
    _tick();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _voiceTimer?.cancel();
    if (_voice.recording) unawaited(_voice.cancel());
    _voice.dispose();
    _input.dispose();
    super.dispose();
  }

  void _tick() async {
    await _fetch();
    if (!mounted) return;
    _poll = Timer(chatPollDelay(_idle), _tick);
  }

  Future<void> _startVoice() async {
    HapticFeedback.mediumImpact();
    try {
      if (!await _voice.start()) {
        if (mounted) showRunaSnack(context, 'Permite el micrófono en los ajustes del teléfono para enviar notas de voz.', error: true);
        return;
      }
    } catch (_) {
      if (mounted) showRunaSnack(context, 'No se pudo usar el micrófono.', error: true);
      return;
    }
    if (!mounted) return;
    setState(() => _voiceSeconds = 0);
    _voiceTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      final s = _voice.elapsed;
      if (s >= VoiceRecorder.maxSeconds) {
        _finishVoice();
      } else if (s != _voiceSeconds) {
        setState(() => _voiceSeconds = s);
      }
    });
  }

  Future<void> _cancelVoice() async {
    _voiceTimer?.cancel();
    await _voice.cancel();
    if (mounted) setState(() => _voiceSeconds = 0);
  }

  Future<void> _finishVoice() async {
    _voiceTimer?.cancel();
    final note = await _voice.stop();
    if (!mounted) return;
    setState(() => _voiceSeconds = 0);
    if (note == null) {
      showRunaSnack(context, 'La nota de voz fue muy corta.');
      return;
    }
    setState(() => _sendingVoice = true);
    try {
      final sent = await RunaScope.of(context).api.sendDirectVoice(_token, widget.friend.id, note.bytes, seconds: note.seconds);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        if (!_messages.any((m) => m.id == sent.id)) _messages.add(sent);
      });
      _wake();
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _sendingVoice = false);
    }
  }

  /// Vuelve a consultar seguido (llegó o se envió algo).
  void _wake() {
    _idle = 0;
    _poll?.cancel();
    _poll = Timer(const Duration(seconds: 2), _tick);
  }

  void _onTyping() {
    if (_input.text.trim().isEmpty) return;
    final now = DateTime.now();
    if (now.difference(_typingSent) < const Duration(seconds: 4)) return;
    _typingSent = now;
    RunaScope.of(context).api.sendTyping(_token, widget.friend.id).catchError((Object _) {});
    if (_idle > 0) _wake();
  }

  Future<void> _fetch() async {
    if (_loading) return;
    _loading = true;
    try {
      // Si mi último mensaje aún no está visto, se vuelve a pedir desde él para saber cuándo lo leen.
      final lastMine = _messages.lastWhere((m) => m.mine, orElse: () => DirectMessage(id: 0, text: '', mine: true, at: DateTime(2000)));
      var after = _messages.isEmpty ? 0 : _messages.last.id;
      if (lastMine.id > 0 && !lastMine.read) after = lastMine.id - 1;
      final thread = await RunaScope.of(context).api.directThread(_token, widget.friend.id, after: after);
      if (!mounted) return;
      final fresh = thread.messages;
      final news = fresh.where((m) => !_messages.any((x) => x.id == m.id)).toList();
      final changed = news.isNotEmpty || fresh.any((m) => _messages.any((x) => x.id == m.id && x.read != m.read));
      if (news.isNotEmpty && news.any((m) => !m.mine)) HapticFeedback.selectionClick();
      _idle = news.isNotEmpty || thread.typing ? 0 : _idle + 1;
      if (changed || _error != null || thread.typing != _typing || !_loaded) {
        setState(() {
          for (final m in fresh) {
            final i = _messages.indexWhere((x) => x.id == m.id);
            if (i >= 0) _messages[i] = m;
          }
          _messages.addAll(news);
          _typing = thread.typing;
          _error = null;
          _loaded = true;
        });
      }
    } on RunaApiException catch (error) {
      _idle++;
      if (mounted && _messages.isEmpty) setState(() => _error = error.message);
    } finally {
      _loading = false;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    try {
      final sent = await RunaScope.of(context).api.sendDirectMessage(_token, widget.friend.id, text);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        if (!_messages.any((m) => m.id == sent.id)) _messages.add(sent);
      });
      _wake();
    } on RunaApiException catch (error) {
      _input.text = text;
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _sendPhoto() async {
    final picked = await pickRunaImage(context, title: 'Enviar una foto', maxSide: 1600);
    if (picked == null || !mounted) return;
    final text = _input.text.trim();
    setState(() => _sendingPhoto = true);
    try {
      final sent = await RunaScope.of(context).api.sendDirectPhoto(_token, widget.friend.id, picked.bytes, text: text);
      if (!mounted) return;
      _input.clear();
      setState(() {
        if (!_messages.any((m) => m.id == sent.id)) _messages.add(sent);
      });
      _wake();
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _sendingPhoto = false);
    }
  }

  Future<void> _report(DirectMessage message) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reportar mensaje'),
        content: const Text('La organización revisará este mensaje. Úsalo ante spam, insultos o estafas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reportar')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await RunaScope.of(context).api.reportMessage(_token, message.id);
      if (mounted) showRunaSnack(context, 'Gracias. La organización revisará el mensaje.');
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages.reversed.toList(growable: false);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: () => pushPage(context, PlayerProfilePage(playerId: widget.friend.id)),
          child: Row(children: [
            _Avatar(name: widget.friend.nickname, photo: widget.friend.photo, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.friend.nickname.toUpperCase()),
                if (widget.friend.squad.isNotEmpty)
                  Text(widget.friend.squad, style: const TextStyle(fontFamily: kBodyFont, fontSize: 11.5, color: RunaColors.muted, letterSpacing: 0)),
              ]),
            ),
          ]),
        ),
      ),
      body: Column(children: [
        Expanded(
          child: _error != null
              ? RunaEmpty(emoji: '📡', title: 'Sin conexión', message: _error!)
              : !_loaded
                  ? const SkeletonList(rows: 6, dark: false)
                  : messages.isEmpty
                  ? RunaEmpty(emoji: '👋', title: 'Saluda a ${widget.friend.nickname}', message: 'Propón una partida o comparte tu última jugada.')
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final m = messages[index];
                        final time = '${m.at.hour.toString().padLeft(2, '0')}:${m.at.minute.toString().padLeft(2, '0')}';
                        return Align(
                          alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                          child: GestureDetector(
                            onLongPress: m.mine ? null : () => _report(m),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
                              decoration: BoxDecoration(
                                color: m.mine ? RunaColors.gold : RunaColors.card,
                                border: m.mine ? null : Border.all(color: RunaColors.line),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                if (m.photo != null)
                                  GestureDetector(
                                    onTap: () => pushPage(context, ZoomImagePage(url: m.photo!)),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 280), child: RunaNetImage(m.photo!, fit: BoxFit.cover, dark: !m.mine)),
                                    ),
                                  ),
                                if (m.audio != null) VoiceNotePlayer(url: m.audio!, seconds: m.audioSeconds, mine: m.mine),
                                if (m.photo != null && m.text.isNotEmpty) const SizedBox(height: 6),
                                if (m.text.isNotEmpty) Text(m.text, style: TextStyle(color: m.mine ? RunaColors.ink : RunaColors.text, fontSize: 15)),
                                const SizedBox(height: 2),
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text(time, style: TextStyle(fontSize: 10.5, color: m.mine ? RunaColors.ink.withOpacity(0.6) : RunaColors.muted)),
                                  if (m.mine) ...[
                                    const SizedBox(width: 4),
                                    Icon(m.read ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.checkmark_alt, size: 13, color: RunaColors.ink.withOpacity(m.read ? 0.85 : 0.5)),
                                    if (m.read && index == messages.indexWhere((x) => x.mine))
                                      Text(' visto', style: TextStyle(fontSize: 10.5, color: RunaColors.ink.withOpacity(0.7))),
                                  ],
                                ]),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _typing
              ? Padding(
                  key: const ValueKey('typing'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(children: [
                    const TypingDots(),
                    const SizedBox(width: 8),
                    Text('${widget.friend.nickname} está escribiendo…', style: const TextStyle(color: RunaColors.muted, fontSize: 12.5)),
                  ]),
                )
              : const SizedBox(width: double.infinity),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
            decoration: const BoxDecoration(color: RunaColors.card, border: Border(top: BorderSide(color: RunaColors.line))),
            child: _voice.recording
                ? VoiceRecordingBar(seconds: _voiceSeconds, onCancel: _cancelVoice, onSend: _finishVoice)
                : Row(children: [
              IconButton(
                key: const ValueKey('dm-photo'),
                tooltip: 'Enviar foto',
                onPressed: _sendingPhoto ? null : _sendPhoto,
                icon: _sendingPhoto
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(CupertinoIcons.camera_fill, color: RunaColors.goldText),
              ),
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Escribe un mensaje…', counterText: '', isDense: true),
                ),
              ),
              IconButton(
                key: const ValueKey('dm-voice'),
                tooltip: 'Nota de voz',
                onPressed: _sendingVoice ? null : _startVoice,
                icon: _sendingVoice
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(CupertinoIcons.mic_fill, color: RunaColors.goldText),
              ),
              IconButton.filled(
                tooltip: 'Enviar',
                style: IconButton.styleFrom(backgroundColor: RunaColors.gold, foregroundColor: RunaColors.ink),
                onPressed: _send,
                icon: const Icon(CupertinoIcons.paperplane_fill),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
