import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'event_detail_page.dart';
import 'squads_page.dart';
import 'modules.dart';
import 'widgets.dart';

/// Próximos eventos e inscripciones activas.
class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  int _filter = 0;

  static const _labels = ['Inscripción abierta', 'Próximos', 'Finalizados', 'Favoritos'];

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final content = state.content!;
    final lists = <List<EventItem>>[
      content.openForRegistration,
      content.upcoming,
      content.past,
      content.events.where((e) => state.isEventFavorite(e.id)).toList(growable: false),
    ];
    final items = lists[_filter];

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
                kicker: 'Temporada Runa Fire',
                title: 'Eventos',
                subtitle: 'Inscribe a tu escuadra en los torneos activos y revisa fechas, sedes y premios.',
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: ChipFilters(
                  labels: _labels,
                  index: _filter,
                  counts: lists.map((l) => l.length).toList(),
                  onChanged: (i) => setState(() => _filter = i),
                ),
              ),
            ),
            if (items.isEmpty)
              SliverToBoxAdapter(
                child: PageBody(
                  child: EmptyState(
                    icon: _filter == 3 ? CupertinoIcons.heart : CupertinoIcons.calendar_badge_minus,
                    title: _filter == 3 ? 'Sin favoritos' : 'Nada por aquí',
                    message: _filter == 0
                        ? 'No hay inscripciones abiertas en este momento. Te avisaremos cuando abra la próxima.'
                        : _filter == 3
                            ? 'Toca el corazón de un evento para tenerlo a mano.'
                            : 'No hay eventos en esta lista.',
                    actionLabel: _filter == 0 ? 'Ver próximos' : null,
                    onAction: _filter == 0 ? () => setState(() => _filter = 1) : null,
                  ),
                ),
              )
            else
              SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final event = items[index];
                  return PageBody(
                    child: event.isPast
                        ? EventRow(event: event, onTap: () => pushPage(context, EventDetailPage(event: event)))
                        : EventCard(
                            event: event,
                            onTap: () => pushPage(context, EventDetailPage(event: event)),
                            onRegister: event.registrationOpen
                                ? () => openSquadRegistration(context)
                                : null,
                          ),
                  );
                },
              ),
            const SliverToBoxAdapter(child: BottomInset(extra: 28)),
          ],
        ),
      ),
    );
  }
}
