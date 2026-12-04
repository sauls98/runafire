import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../platform_models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'friends_page.dart';
import 'links.dart';
import 'login_page.dart';
import 'modules.dart';
import 'social_plus.dart';
import 'widgets.dart';

String _token(BuildContext context) => RunaScope.of(context).account.session?.apiToken ?? '';

String _ago(DateTime? date) {
  if (date == null) return '';
  final d = DateTime.now().difference(date);
  if (d.inMinutes < 1) return 'ahora';
  if (d.inHours < 1) return 'hace ${d.inMinutes} min';
  if (d.inDays < 1) return 'hace ${d.inHours} h';
  if (d.inDays < 7) return 'hace ${d.inDays} d';
  return '${date.day}/${date.month}/${date.year}';
}

Widget _avatar(String name, String? photo, {double size = 40}) => CircleAvatar(
      radius: size / 2,
      backgroundColor: RunaColors.gold,
      backgroundImage: photo != null ? CachedNetworkImageProvider(photo) : null,
      child: photo == null ? Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(), style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w800)) : null,
    );

Widget _signedOut(BuildContext context, String title, String message) => PageBody(
      child: EmptyState(icon: CupertinoIcons.person_crop_circle, title: title, message: message, actionLabel: 'Ingresar', onAction: () => pushPage(context, const LoginPage())),
    );

// =====================================================================================================================
// Competir → Sala: claves autorizadas por el servidor + historial de partidas
// =====================================================================================================================

class RoomPage extends StatefulWidget {
  const RoomPage({super.key});

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  List<RoomInfo>? _rooms;
  MatchHistory? _history;
  String? _error;
  bool _started = false;
  Timer? _poll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
    // Mientras está abierta, revisa cada 30 s por si publican las claves.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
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
      final rooms = await api.myRoom(token);
      final history = await api.myHistory(token);
      if (mounted) {
        setState(() {
          _rooms = rooms;
          _history = history;
          _error = null;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    HapticFeedback.selectionClick();
    showRunaSnack(context, '$label copiado');
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _token(context).isNotEmpty;
    final rooms = _rooms;
    final history = _history;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: RunaTopBar(title: 'Competir', bottom: const CompeteSections(), onNotifications: () => openNotifications(context), onSupport: () => openSupport(context)),
      body: !signedIn
          ? Column(children: [const TopInset(), Expanded(child: _signedOut(context, 'Tu sala de juego', 'Ingresa con Gmail para ver tu sala, las claves y tu historial de partidas.'))])
          : RefreshIndicator(
              onRefresh: _load,
              edgeOffset: MediaQuery.paddingOf(context).top,
              child: ListView(padding: EdgeInsets.zero, children: [
                const TopInset(),
                PageBody(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SectionTitle(title: 'Mi', accent: 'sala'),
                    if (_error != null && rooms == null) NoticeBox(icon: CupertinoIcons.wifi_exclamationmark, title: 'Sin conexión', message: _error!),
                    if (rooms == null && _error == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
                    if (rooms != null && rooms.isEmpty)
                      const Panel(
                        accent: false,
                        child: Text('Cuando tu escuadra esté aprobada en un torneo, aquí verás tu sala, la hora de la partida y las claves.', textAlign: TextAlign.center),
                      ),
                    for (final room in rooms ?? const <RoomInfo>[]) _roomCard(room),
                    const SizedBox(height: 10),
                    const SectionTitle(title: 'Mi', accent: 'historial'),
                    if (history != null) ...[
                      Row(children: [
                        _stat('${history.played}', 'Partidas'),
                        const SizedBox(width: 10),
                        _stat('${history.kills}', 'Bajas'),
                        const SizedBox(width: 10),
                        _stat('${history.best}', 'Mejor partida'),
                      ]),
                      const SizedBox(height: 10),
                      if (history.matches.isEmpty)
                        const Panel(accent: false, child: Text('Tus partidas oficiales aparecerán aquí después de cada torneo (con tu ID de Free Fire vinculado).', textAlign: TextAlign.center)),
                      for (final m in history.matches)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(backgroundColor: RunaColors.ink, child: Icon(CupertinoIcons.scope, color: RunaColors.gold, size: 20)),
                          title: Text(m.match.isEmpty ? m.tournament : '${m.match} · ${m.tournament}', maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text([if (m.squad.isNotEmpty) m.squad, if (m.date.isNotEmpty) m.date].join(' · ')),
                          trailing: Text('${m.kills} 💀', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        ),
                    ],
                  ]),
                ),
                const BottomInset(extra: 28),
              ]),
            ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: RunaColors.ink, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Text(value, style: const TextStyle(color: RunaColors.gold, fontSize: 24, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
      );

  Widget _roomCard(RoomInfo room) {
    final color = switch (room.state) {
      'lista' => const Color(0xff16a34a),
      'bloqueada' => RunaColors.danger,
      _ => const Color(0xffc98a00),
    };
    final card = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [RunaColors.ink, Color(0xff2a2110)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withOpacity(0.6), width: 1.4),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(room.squad, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
            child: Text(room.ready ? 'CLAVES LISTAS' : room.state.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ]),
        if (room.tournament.isNotEmpty) Text(room.tournament, style: const TextStyle(color: Colors.white60)),
        const SizedBox(height: 10),
        if (room.room.isNotEmpty) Text('🏟️ ${room.room}${room.match.isNotEmpty ? ' · ${room.match}' : ''}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        if (room.time != null)
          Text('🕒 ${room.time!.day}/${room.time!.month} a las ${room.time!.hour.toString().padLeft(2, '0')}:${room.time!.minute.toString().padLeft(2, '0')}', style: const TextStyle(color: Colors.white70)),
        if (room.time != null && room.time!.isAfter(DateTime.now()) && room.time!.difference(DateTime.now()) < const Duration(days: 3)) ...[
          const SizedBox(height: 10),
          CountdownBlocks(target: room.time!, compact: true),
        ],
        if (room.ready) ...[
          const SizedBox(height: 12),
          if (room.link != null)
            GradientButtonLite(label: 'Entrar a la sala', icon: CupertinoIcons.game_controller_solid, onTap: () => openPhotoDownload(room.link!))
          else ...[
            _keyRow('ID de sala', room.roomId ?? ''),
            _keyRow('Contraseña', room.password ?? ''),
          ],
        ],
        const SizedBox(height: 8),
        Text(room.message, style: TextStyle(color: room.ready ? const Color(0xffffd56a) : Colors.white70, fontSize: 13)),
      ]),
    );
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: room.ready ? PulseGlow(color: color, child: card) : card);
  }

  Widget _keyRow(String label, String value) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              SelectableText(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
            ]),
          ),
          IconButton(tooltip: 'Copiar $label', icon: const Icon(CupertinoIcons.doc_on_doc, color: RunaColors.gold), onPressed: () => _copy(label, value)),
        ]),
      );
}

/// Botón dorado compacto.
class GradientButtonLite extends StatelessWidget {
  const GradientButtonLite({super.key, required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(gradient: RunaColors.goldGradient, borderRadius: BorderRadius.circular(16)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: RunaColors.ink),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: RunaColors.ink, fontWeight: FontWeight.w900, fontSize: 16)),
            ]),
          ),
        ),
      );
}

// =====================================================================================================================
// RUNA XP: tarjeta de nivel e insignias + ranking
// =====================================================================================================================

class XpCard extends StatefulWidget {
  const XpCard({super.key});

  @override
  State<XpCard> createState() => _XpCardState();
}

class _XpCardState extends State<XpCard> {
  XpInfo? _xp;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final token = _token(context);
    if (token.isEmpty) return;
    RunaScope.of(context).api.myXp(token).then((v) {
      if (!mounted) return;
      setState(() => _xp = v);
      _checkLevelUp(v);
    }).catchError((Object _) {});
  }

  /// Confeti si subió de nivel desde la última vez que vio su XP en este teléfono.
  Future<void> _checkLevelUp(XpInfo xp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const key = 'runa.xp.level.seen';
      final seen = prefs.getInt(key) ?? 0;
      await prefs.setInt(key, xp.level);
      if (seen > 0 && xp.level > seen && mounted) {
        celebrate(context);
        showRunaSnack(context, '🎉 ¡Subiste a nivel ${xp.level}: ${xp.title}!');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final xp = _xp;
    if (xp == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: InkWell(
        key: const ValueKey('xp-card'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => pushPage(context, RankingPage(xp: xp)),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [RunaColors.ink, Color(0xff3a2a0c)]), borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RunaColors.goldGradient),
                child: Text('${xp.level}', style: const TextStyle(color: RunaColors.ink, fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('RUNA XP', style: TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  Text('Nivel ${xp.level} · ${xp.title}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  AnimatedCount(xp.xp, suffix: ' XP · faltan ${xp.next - xp.xp} para el nivel ${xp.level + 1}', style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
                ]),
              ),
              const Icon(CupertinoIcons.chevron_right, color: Colors.white54),
            ]),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: xp.progress),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: Colors.white12, valueColor: const AlwaysStoppedAnimation(RunaColors.gold)),
              ),
            ),
            if (xp.badges.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final b in xp.badges)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(20)),
                    child: Text('${b.icon} ${b.name}', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

class RankingPage extends StatefulWidget {
  const RankingPage({super.key, required this.xp});

  final XpInfo xp;

  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  bool _canton = false;
  List<RankingEntry>? _rows;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rows == null) _load();
  }

  Future<void> _load() async {
    final state = RunaScope.of(context);
    final canton = _canton ? (state.account.profile?.canton ?? '') : null;
    try {
      final rows = await state.api.ranking(_token(context), canton: canton);
      if (mounted) setState(() => _rows = rows);
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() => _rows = const []);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final xp = widget.xp;
    final rows = _rows;
    final myCanton = RunaScope.of(context).account.profile?.canton ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('RUNA XP')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Text('Nivel ${xp.level} · ${xp.title}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        Text('${xp.xp} XP', style: const TextStyle(color: RunaColors.muted)),
        const SizedBox(height: 12),
        const Text('Cómo ganaste tu XP', style: TextStyle(fontWeight: FontWeight.w800)),
        for (final (label, points) in xp.breakdown) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(label), trailing: Text('+$points', style: const TextStyle(fontWeight: FontWeight.w800))),
        if (xp.breakdown.isEmpty) const Text('Completa tu perfil gamer, agrega amigos, publica y juega torneos para subir de nivel.'),
        const SizedBox(height: 8),
        const Text('Se gana jugando torneos, con tus bajas, amigos, fotos aprobadas, publicaciones y «me gusta». Se calcula con datos reales: no se puede comprar.',
            style: TextStyle(color: RunaColors.muted, fontSize: 12.5)),
        if (xp.season != null) ...[const SizedBox(height: 16), _SeasonCard(season: xp.season!)],
        if (xp.badges.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Logros desbloqueados (${xp.badges.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final b in xp.badges)
              Tooltip(
                message: b.detail,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: const Color(0xfffff3d1), borderRadius: BorderRadius.circular(20), border: Border.all(color: RunaColors.gold)),
                  child: Text('${b.icon} ${b.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
          ]),
        ],
        if (xp.locked.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text('Por desbloquear', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          for (final g in xp.locked)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Opacity(opacity: 0.45, child: Text(g.icon, style: const TextStyle(fontSize: 26))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w800))),
                      Text('${g.current.clamp(0, g.goal)}/${g.goal}', style: const TextStyle(color: RunaColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ]),
                    Text(g.detail, style: const TextStyle(color: RunaColors.muted, fontSize: 12.5)),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: g.progress, minHeight: 6, backgroundColor: RunaColors.line, valueColor: const AlwaysStoppedAnimation(RunaColors.gold)),
                    ),
                  ]),
                ),
              ]),
            ),
        ],
        const SizedBox(height: 18),
        Row(children: [
          const Expanded(child: Text('Ranking', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
          SegmentedButton<bool>(
            segments: [
              const ButtonSegment(value: false, label: Text('General')),
              ButtonSegment(value: true, label: Text(myCanton.isEmpty ? 'Mi cantón' : myCanton), enabled: myCanton.isNotEmpty),
            ],
            selected: {_canton},
            onSelectionChanged: (v) {
              setState(() {
                _canton = v.first;
                _rows = null;
              });
              _load();
            },
          ),
        ]),
        const SizedBox(height: 8),
        if (rows == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
        for (final r in rows ?? const <RankingEntry>[])
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(color: r.me ? const Color(0xfffff3d1) : Colors.white, borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              onTap: r.me ? null : () => pushPage(context, PlayerProfilePage(playerId: r.card.id)),
              leading: SizedBox(
                width: 72,
                child: Row(children: [
                  SizedBox(width: 26, child: Text(r.position <= 3 ? ['🥇', '🥈', '🥉'][r.position - 1] : '${r.position}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                  _avatar(r.card.nickname, r.card.photo, size: 38),
                ]),
              ),
              title: Text(r.card.nickname, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('Nivel ${r.level} · ${r.title}${r.card.canton.isNotEmpty ? ' · ${r.card.canton}' : ''}'),
              trailing: Text('${r.xp} XP', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
      ]),
    );
  }
}

class _SeasonCard extends StatelessWidget {
  const _SeasonCard({required this.season});

  final XpSeason season;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('xp-season'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [RunaColors.ink, Color(0xff3a2a0c)]), borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('🔥', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 8),
          Expanded(child: Text(season.name.toUpperCase(), style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900, letterSpacing: 0.8))),
          Text(season.daysLeft == 0 ? 'último día' : 'quedan ${season.daysLeft} d', style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
        ]),
        const SizedBox(height: 6),
        Text('${season.points} puntos este mes', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(
          season.breakdown.isEmpty ? 'Publica, juega y recibe reacciones este mes para sumar puntos de temporada.' : season.breakdown.map((p) => '${p.$1} +${p.$2}').join(' · '),
          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
        ),
        const SizedBox(height: 4),
        const Text('La temporada se reinicia el día 1 de cada mes. Tu XP y nivel no se pierden.', style: TextStyle(color: Colors.white38, fontSize: 11.5)),
      ]),
    );
  }
}

// =====================================================================================================================
// Chat de escuadra (RUNA CHAT de grupo)
// =====================================================================================================================

class SquadChatPage extends StatefulWidget {
  const SquadChatPage({super.key, required this.squadId, required this.name});

  final int squadId;
  final String name;

  @override
  State<SquadChatPage> createState() => _SquadChatPageState();
}

class _SquadChatPageState extends State<SquadChatPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<SquadChatMessage> _messages = [];
  Timer? _poll;
  bool _started = false;
  int _idle = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _tick();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _tick() async {
    await _fetch();
    if (mounted) _poll = Timer(chatPollDelay(_idle), _tick);
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    try {
      final after = _messages.isEmpty ? 0 : _messages.last.id;
      final fresh = await RunaScope.of(context).api.squadChat(_token(context), widget.squadId, after: after);
      _idle = fresh.isEmpty ? _idle + 1 : 0;
      if (!mounted || fresh.isEmpty) return;
      setState(() => _messages.addAll(fresh.where((m) => _messages.every((x) => x.id != m.id))));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });
    } on RunaApiException {
      // Reintenta en el siguiente sondeo.
      _idle++;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    try {
      await RunaScope.of(context).api.sendSquadMessage(_token(context), widget.squadId, text);
      await _fetch();
    } on RunaApiException catch (error) {
      if (mounted) {
        _input.text = text;
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('🛡️ ${widget.name}')),
      body: Column(children: [
        Expanded(
          child: _messages.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Chat privado de tu escuadra: coordinen horarios, roles y estrategia.', textAlign: TextAlign.center)))
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: _messages.length,
                  itemBuilder: (context, i) {
                    final m = _messages[i];
                    return Align(
                      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(color: m.mine ? RunaColors.gold : Colors.white, borderRadius: BorderRadius.circular(16)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (!m.mine) Text(m.nickname, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: RunaColors.goldText)),
                          Text(m.text, style: const TextStyle(fontSize: 15)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
            child: Row(children: [
              Expanded(child: TextField(key: const ValueKey('squad-chat-input'), controller: _input, maxLength: 1000, decoration: const InputDecoration(hintText: 'Mensaje a tu escuadra', counterText: ''), onSubmitted: (_) => _send())),
              IconButton(icon: const Icon(CupertinoIcons.paperplane_fill, color: RunaColors.goldText), onPressed: _send),
            ]),
          ),
        ),
      ]),
    );
  }
}
