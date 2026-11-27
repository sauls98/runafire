import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'result_detail_page.dart';
import 'modules.dart';
import 'widgets.dart';

/// Resultados de los últimos eventos.
class ResultsPage extends StatelessWidget {
  const ResultsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final results = state.content!.results;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: RunaTopBar(
        title: 'Competir',
        bottom: const CompeteSections(),
        onNotifications: () => openNotifications(context),
        onSupport: () => openSupport(context),
      ),
      body: RefreshIndicator(
        color: RunaColors.ink,
        backgroundColor: RunaColors.gold,
        onRefresh: () => state.refresh(force: true),
        edgeOffset: MediaQuery.paddingOf(context).top,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: TopInset()),
            const SliverToBoxAdapter(
              child: PageHero(
                kicker: 'Clasificación oficial',
                title: 'Resultados',
                subtitle: 'Campeones, tablas de puntos y MVP de los últimos eventos.',
                trailing: AppIcon(icon: CupertinoIcons.rosette, size: 60),
              ),
            ),
            if (results.isEmpty)
              const SliverToBoxAdapter(
                child: PageBody(
                  padding: EdgeInsets.fromLTRB(18, 18, 18, 0),
                  child: EmptyState(
                    icon: CupertinoIcons.rosette,
                    title: 'Sin resultados',
                    message: 'Los resultados se publican al terminar cada evento.',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 18),
                sliver: SliverList.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, index) => PageBody(
                    child: ResultCard(
                      result: results[index],
                      onTap: () => pushPage(context, ResultDetailPage(result: results[index])),
                    ),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: BottomInset(extra: 28)),
          ],
        ),
      ),
    );
  }
}
