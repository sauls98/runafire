import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../platform_models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'links.dart';
import 'social_plus.dart';
import 'widgets.dart';

// «En vivo»: clasificación, próximas partidas, top de bajas y transmisión del torneo en curso (los mismos datos de
// la web). Se actualiza sola cada 30 s mientras está abierta (el servidor la guarda 20 s en caché).

String _clock(DateTime? d) => d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _when(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;
  final label = diff == 0 ? 'Hoy' : (diff == 1 ? 'Mañana' : '${d.day}/${d.month}');
  return '$label · ${_clock(d)}';
}

class LivePage extends StatefulWidget {
  const LivePage({super.key});

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  LiveBoard? _board;
  String? _error;
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final board = await RunaScope.of(context).api.liveBoard();
      if (mounted) {
        setState(() {
          _board = board;
          _error = null;
        });
      }
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    return Scaffold(
      appBar: AppBar(title: Row(mainAxisSize: MainAxisSize.min, children: [if (board?.live == true) ...[const LiveDot(), const SizedBox(width: 8)], const Text('EN VIVO')])),
      body: RefreshIndicator(
        onRefresh: _load,
        child: board == null
            ? ListView(children: [
                const SizedBox(height: 80),
                _error != null ? RunaEmpty(emoji: '📡', title: 'Sin conexión', message: _error!, action: 'Reintentar', onAction: _load) : const Center(child: CircularProgressIndicator()),
              ])
            : board.empty
                ? ListView(children: const [SizedBox(height: 60), RunaEmpty(emoji: '🏁', title: 'Sin torneo en curso', message: 'Cuando empiece el próximo torneo verás aquí la tabla y las partidas en vivo.')])
                : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
                    Text(board.tournament, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    Text(
                      [if (board.phase.isNotEmpty) board.phase, '${board.played} partidas jugadas', if (board.updated != null) 'actualizado ${_clock(board.updated)}'].join(' · '),
                      style: const TextStyle(color: RunaColors.muted, fontSize: 12.5),
                    ),
                    if (_error != null)
                      Padding(padding: const EdgeInsets.only(top: 6), child: Text('⚠️ $_error · se muestra lo último', style: const TextStyle(color: RunaColors.muted, fontSize: 12))),
                    if (board.stream != null) ...[const SizedBox(height: 14), _StreamCard(stream: board.stream!)],
                    if (board.matches.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const SectionTitle(title: 'Próximas', accent: 'partidas'),
                      for (final m in board.matches)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(color: m.live ? const Color(0xfffee2e2) : RunaColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: RunaColors.line)),
                          child: ListTile(
                            dense: true,
                            leading: m.live ? const LiveDot() : const Icon(CupertinoIcons.time, color: RunaColors.goldText),
                            title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: m.room.isEmpty ? null : Text(m.room),
                            trailing: Text(m.live ? 'EN JUEGO' : _when(m.at), style: TextStyle(fontWeight: FontWeight.w800, color: m.live ? const Color(0xffdc2626) : RunaColors.text)),
                          ),
                        ),
                    ],
                    const SizedBox(height: 20),
                    const SectionTitle(title: 'Tabla de', accent: 'posiciones'),
                    if (board.table.isEmpty) const Text('Aún no hay resultados oficiales.', style: TextStyle(color: RunaColors.muted)),
                    if (board.table.isNotEmpty) _Table(rows: board.table),
                    if (board.players.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const SectionTitle(title: 'Top', accent: 'bajas'),
                      for (final (i, p) in board.players.indexed)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: SizedBox(width: 30, child: Text(i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                          title: Text(p.nickname, style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('${p.team} · ${p.matches} partidas · ${p.average.toStringAsFixed(1)} por partida'),
                          trailing: Text('${p.kills} 💀', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                        ),
                    ],
                  ]),
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.rows});

  final List<LiveStanding> rows;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: RunaColors.muted);
    Widget cell(String text, {double width = 40, TextStyle? style}) => SizedBox(width: width, child: Text(text, textAlign: TextAlign.center, style: style));
    return Container(
      decoration: BoxDecoration(color: RunaColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: RunaColors.line)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(children: [
            cell('#', width: 28, style: head),
            const Expanded(child: Text('ESCUADRA', style: head)),
            cell('PART', style: head),
            cell('BAJAS', width: 44, style: head),
            cell('PTS', style: head),
          ]),
        ),
        for (final r in rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: r.status == 'qualified' ? const Color(0xffecfdf5) : (r.status == 'eliminated' ? const Color(0xfff5f5f4) : null),
              border: const Border(top: BorderSide(color: RunaColors.line)),
            ),
            child: Row(children: [
              cell(r.position <= 3 ? ['🥇', '🥈', '🥉'][r.position - 1] : '${r.position}', width: 28, style: const TextStyle(fontWeight: FontWeight.w900)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.team, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: r.status == 'eliminated' ? RunaColors.muted : RunaColors.text)),
                  if (r.canton.isNotEmpty || r.booyahs > 0)
                    Text([if (r.canton.isNotEmpty) r.canton, if (r.booyahs > 0) '${r.booyahs} 🏆', if (r.status == 'qualified') 'clasificada'].join(' · '),
                        style: const TextStyle(fontSize: 11.5, color: RunaColors.muted)),
                ]),
              ),
              cell('${r.matches}'),
              cell('${r.kills}', width: 44),
              cell('${r.points}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ]),
          ),
      ]),
    );
  }
}

class _StreamCard extends StatelessWidget {
  const _StreamCard({required this.stream});

  final LiveStream stream;

  @override
  Widget build(BuildContext context) {
    final url = stream.url;
    return InkWell(
      key: const ValueKey('live-stream'),
      borderRadius: BorderRadius.circular(18),
      onTap: url == null
          ? null
          : () async {
              if (!await openPhotoDownload(url) && context.mounted) showRunaSnack(context, 'No se pudo abrir la transmisión.', error: true);
            },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [RunaColors.ink, Color(0xff3a2a0c)]), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: stream.live ? const Color(0xffdc2626) : RunaColors.gold, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.play_fill, color: stream.live ? Colors.white : RunaColors.ink),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(stream.live ? '🔴 TRANSMITIENDO AHORA' : 'PRÓXIMA TRANSMISIÓN', style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 0.8)),
              Text(stream.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              Text([if (stream.platform.isNotEmpty) stream.platform, if (!stream.live && stream.at != null) _when(stream.at)].join(' · '),
                  style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
            ]),
          ),
          if (url != null) const Icon(CupertinoIcons.arrow_up_right_square, color: Colors.white54),
        ]),
      ),
    );
  }
}

/// Punto rojo que late (algo está en vivo).
class LiveDot extends StatefulWidget {
  const LiveDot({super.key});

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
        child: Container(width: 11, height: 11, decoration: const BoxDecoration(color: Color(0xffdc2626), shape: BoxShape.circle)),
      );
}

/// Acceso en Inicio: aparece cuando hay un torneo en curso y resalta si hay algo en vivo.
class HomeLiveBanner extends StatefulWidget {
  const HomeLiveBanner({super.key});

  @override
  State<HomeLiveBanner> createState() => _HomeLiveBannerState();
}

class _HomeLiveBannerState extends State<HomeLiveBanner> {
  LiveBoard? _board;
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
    _timer = Timer.periodic(const Duration(minutes: 2), (_) {
      if (mounted && TickerMode.of(context)) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final board = await RunaScope.of(context).api.liveBoard();
      if (mounted) setState(() => _board = board);
    } catch (_) {
      // Sin conexión: el acceso simplemente no aparece.
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    if (board == null || board.empty) return const SizedBox.shrink();
    final leader = board.table.isEmpty ? null : board.table.first;
    final next = board.matches.isEmpty ? null : board.matches.first;
    final subtitle = board.live
        ? (board.stream?.live == true ? 'Transmisión en curso · toca para ver la tabla' : 'Partida en juego · tabla al momento')
        : [if (leader != null && leader.points > 0) 'Líder: ${leader.team} (${leader.points} pts)', if (next != null) 'Próxima: ${_when(next.at)}'].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: InkWell(
        key: const ValueKey('home-live'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => pushPage(context, const LivePage()),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: board.live ? const Color(0xff1f0a0a) : RunaColors.ink,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: board.live ? const Color(0xffdc2626) : RunaColors.gold.withOpacity(0.4)),
          ),
          child: Row(children: [
            board.live ? const LiveDot() : const Icon(CupertinoIcons.chart_bar_alt_fill, color: RunaColors.gold, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(board.live ? 'EN VIVO · ${board.tournament}' : 'TABLA EN VIVO · ${board.tournament}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 0.4)),
                if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
              ]),
            ),
            const Icon(CupertinoIcons.chevron_right, color: Colors.white54),
          ]),
        ),
      ),
    );
  }
}
