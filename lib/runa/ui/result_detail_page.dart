import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'edition_links.dart';
import 'photo_viewer_page.dart';
import 'widgets.dart';

class ResultDetailPage extends StatelessWidget {
  const ResultDetailPage({super.key, required this.result});

  final ResultItem result;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final myTeam = state.primaryRegistration?.team;
    final podium = result.standings.take(3).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 200,
            backgroundColor: RunaColors.ink,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  RunaImage(asset: result.cover, decodeWidth: 1000),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x990d0900), Color(0x330d0900), Color(0xf50d0900)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.dateLabel.toUpperCase(),
                          style: const TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            letterSpacing: 0.6,
                            color: RunaColors.gold,
                          ),
                        ),
                        Text(
                          result.event,
                          style: const TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 24,
                            height: 1.02,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: PageBody(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatStrip(
                    items: [
                      ('Escuadras', '${result.totalSquads}'),
                      ('Partidas', result.matches > 0 ? '${result.matches}' : '—'),
                      ('Bajas', '${result.totalKills}'),
                    ],
                  ),
                  if (result.summary.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(result.summary, style: Theme.of(context).textTheme.bodyLarge),
                  ],
                  if (podium.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Podio', accent: 'oficial'),
                    _Podium(rows: podium),
                  ],
                  if (result.mvp.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    NoticeBox(icon: CupertinoIcons.flame_fill, title: 'MVP del evento', message: result.mvp),
                  ],
                  const SizedBox(height: 24),
                  const SectionTitle(title: 'Tabla', accent: 'general'),
                  _StandingsTable(rows: result.standings, highlight: myTeam),
                  EditionWebLinks(links: result.webLinks),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.rows});

  final List<Standing> rows;

  @override
  Widget build(BuildContext context) {
    // Orden visual: 2.º · 1.º · 3.º
    final order = <int>[if (rows.length > 1) 1, 0, if (rows.length > 2) 2];
    const heights = [118.0, 88.0, 70.0];
    // Banners de las escuadras del podio: al tocar un lugar se abren en grande (deslizar entre 1.º, 2.º y 3.º).
    final banners = [
      for (final row in rows)
        if (row.banner.isNotEmpty) Photo(id: 'podio-${row.position}', asset: row.banner, caption: '${row.position}.º lugar · ${row.team}', albumId: 'podio'),
    ];
    void openBanner(Standing row) {
      final index = banners.indexWhere((p) => p.id == 'podio-${row.position}');
      if (index < 0) {
        showRunaSnack(context, '${row.team} aún no tiene banner oficial.');
        return;
      }
      pushPage(context, PhotoViewerPage(photos: banners, initialIndex: index));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final i in order)
          Expanded(
            child: GestureDetector(
              key: ValueKey('podium-${i + 1}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => openBanner(rows[i]),
              child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  if (rows[i].banner.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Image(
                            image: runaImageProvider(rows[i].banner, cacheWidth: 480),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(color: RunaColors.ink),
                          ),
                        ),
                      ),
                    ),
                  if (i == 0) const Icon(CupertinoIcons.rosette, color: RunaColors.gold, size: 30),
                  Text(
                    rows[i].team,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: kDisplayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: i == 0 ? 15 : 13.5,
                      height: 1.05,
                      color: i == 0 ? RunaColors.gold : RunaColors.text,
                    ),
                  ),
                  Text('${rows[i].points} pts', style: const TextStyle(fontSize: 12, color: RunaColors.muted)),
                  const SizedBox(height: 6),
                  Container(
                    height: heights[i],
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      gradient: i == 0 ? RunaColors.goldGradient : null,
                      color: i == 0 ? null : RunaColors.ink,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontFamily: kHeroFont,
                        fontSize: 34,
                        color: i == 0 ? RunaColors.ink : RunaColors.gold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
      ],
    );
  }
}

class _StandingsTable extends StatelessWidget {
  const _StandingsTable({required this.rows, this.highlight});

  final List<Standing> rows;
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(
      fontFamily: kDisplayFont,
      fontWeight: FontWeight.w700,
      fontSize: 12.5,
      letterSpacing: -0.1,
      color: RunaColors.gold,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(kRunaRadius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: RunaColors.card,
          border: Border.all(color: RunaColors.line),
          borderRadius: BorderRadius.circular(kRunaRadius),
        ),
        child: Column(
          children: [
            Container(
              color: RunaColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: const Row(
                children: [
                  SizedBox(width: 34, child: Text('#', style: head)),
                  Expanded(child: Text('ESCUADRA', style: head)),
                  SizedBox(width: 50, child: Text('BAJAS', style: head, textAlign: TextAlign.right)),
                  SizedBox(width: 50, child: Text('PTS', style: head, textAlign: TextAlign.right)),
                ],
              ),
            ),
            for (var i = 0; i < rows.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: rows[i].team == highlight
                      ? RunaColors.goldSoft
                      : (i.isOdd ? RunaColors.paper : RunaColors.card),
                  border: const Border(top: BorderSide(color: RunaColors.line)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text(
                        '${rows[i].position}',
                        style: TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          color: rows[i].position <= 3 ? RunaColors.goldText : RunaColors.muted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rows[i].team, style: const TextStyle(fontSize: 14, color: RunaColors.text)),
                          if (rows[i].canton.isNotEmpty)
                            Text(rows[i].canton, style: const TextStyle(fontSize: 11.5, color: RunaColors.faint)),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      child: Text('${rows[i].kills}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 14)),
                    ),
                    SizedBox(
                      width: 50,
                      child: Text(
                        '${rows[i].points}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 17),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
