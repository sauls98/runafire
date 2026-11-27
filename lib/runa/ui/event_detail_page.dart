import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../models.dart';
import '../theme.dart';
import 'cards.dart';
import 'links.dart';
import 'squads_page.dart';
import 'result_detail_page.dart';
import 'edition_links.dart';
import 'widgets.dart';

class EventDetailPage extends StatelessWidget {
  const EventDetailPage({super.key, required this.event});

  final EventItem event;

  ResultItem? _resultFor(Content content) {
    for (final result in content.results) {
      if (result.event == event.name) return result;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final content = state.content!;
    final favorite = state.isEventFavorite(event.id);
    final reminder = state.reminderOn(event.id);
    final result = _resultFor(content);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 260,
            backgroundColor: RunaColors.ink,
            foregroundColor: Colors.white,
            actions: [
              FavoriteButton(
                active: favorite,
                color: Colors.white,
                semanticLabel:
                    favorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
                onPressed: () => state.toggleEventFavorite(event.id),
              ),
              IconButton(
                tooltip: 'Copiar detalles',
                icon: const Icon(CupertinoIcons.doc_on_doc),
                onPressed: () async {
                  await copyEventDetails(event);
                  if (context.mounted)
                    showRunaSnack(context, 'Detalles copiados');
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: RunaColors.ink,
                    child: Hero(
                      tag: 'runa-event-${event.id}',
                      child: RunaImage(
                          asset: event.cover,
                          decodeWidth: 1000,
                          alignment: Alignment.topCenter),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x990d0900),
                          Color(0x000d0900),
                          Color(0xf00d0900)
                        ],
                        stops: [0, 0.35, 1],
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
                        registrationTag(event),
                        const SizedBox(height: 8),
                        Text(
                          event.name,
                          style: const TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 26,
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
                  Panel(
                    child: Column(
                      children: [
                        _Fact(
                          icon: CupertinoIcons.calendar,
                          label: 'Fecha',
                          value: event.date != null
                              ? formatWeekdayDate(event.date!)
                              : (event.rawDate.isEmpty
                                  ? 'Por confirmar'
                                  : event.rawDate),
                        ),
                        _Fact(
                            icon: CupertinoIcons.clock,
                            label: 'Hora',
                            value: event.timeLabelOrEmpty),
                        _Fact(
                          icon: CupertinoIcons.location_solid,
                          label: 'Sede',
                          value: event.place,
                          onTap: event.place.isEmpty
                              ? null
                              : () async {
                                  final ok = await openMap(event.place);
                                  if (!ok && context.mounted)
                                    showRunaSnack(
                                        context, 'No se pudo abrir el mapa',
                                        error: true);
                                },
                        ),
                        _Fact(
                          icon: CupertinoIcons.gamecontroller_fill,
                          label: 'Modalidad',
                          value: [event.game, event.modality]
                              .where((s) => s.isNotEmpty)
                              .join(' · '),
                        ),
                        _Fact(
                            icon: CupertinoIcons.rosette,
                            label: 'Premio',
                            value: event.prize),
                        _Fact(
                            icon: CupertinoIcons.tickets,
                            label: 'Costo',
                            value: event.fee),
                        if (event.closesOn != null && !event.isPast)
                          _Fact(
                              icon: CupertinoIcons.timer,
                              label: 'Cierre de inscripción',
                              value: formatLongDate(event.closesOn!)),
                      ],
                    ),
                  ),
                  if (event.registrationOpen) ...[
                    const SizedBox(height: 14),
                    Panel(accent: false, child: SlotsBar(event: event)),
                  ],
                  if (!event.isPast && event.startsAt != null) ...[
                    const SizedBox(height: 14),
                    CountdownBlocks(target: event.startsAt!, compact: true),
                  ],
                  if (event.description.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Sobre el', accent: 'evento'),
                    Text(event.description,
                        style: Theme.of(context).textTheme.bodyLarge),
                  ],
                  if (event.rules.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Reglas', accent: 'clave'),
                    Panel(
                      accent: false,
                      child: Column(
                        children: [
                          for (var i = 0; i < event.rules.length; i++)
                            Padding(
                              padding: EdgeInsets.only(
                                  bottom: i == event.rules.length - 1 ? 0 : 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: RunaColors.ink,
                                        borderRadius: BorderRadius.circular(7)),
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(
                                          fontFamily: kDisplayFont,
                                          fontWeight: FontWeight.w700,
                                          color: RunaColors.gold),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Text(event.rules[i],
                                          style: const TextStyle(
                                              fontSize: 14, height: 1.45))),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (event.sessions.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'Programa', accent: 'del día'),
                    _Program(sessions: event.sessions),
                  ],
                  EditionWebLinks(links: event.webLinks),
                  if (!event.isPast) ...[
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final outcome = await state.toggleReminder(event);
                              if (context.mounted)
                                showRunaSnack(context, outcome.message,
                                    error: !outcome.ok);
                            },
                            icon: Icon(
                                reminder
                                    ? CupertinoIcons.bell_solid
                                    : CupertinoIcons.bell,
                                size: 20),
                            label:
                                Text(reminder ? 'AVISO ACTIVO' : 'RECORDARME'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await openCalendar(event);
                              if (!ok && context.mounted)
                                showRunaSnack(
                                    context, 'No se pudo abrir el calendario',
                                    error: true);
                            },
                            icon: const Icon(CupertinoIcons.calendar_badge_plus,
                                size: 20),
                            label: const Text('CALENDARIO'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: event.registrationOpen || result != null
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: event.registrationOpen
                  ? CutButton(
                      label: 'Inscribir mi escuadra',
                      icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                      expand: true,
                      onPressed: () => openSquadRegistration(context),
                    )
                  : CutButton(
                      label: 'Ver resultados',
                      icon: CupertinoIcons.rosette,
                      dark: true,
                      expand: true,
                      onPressed: () =>
                          pushPage(context, ResultDetailPage(result: result!)),
                    ),
            )
          : null,
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(
      {required this.icon,
      required this.label,
      required this.value,
      this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            AppIcon(icon: icon, size: 38, soft: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: kDisplayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                      letterSpacing: 0.6,
                      color: RunaColors.muted,
                    ),
                  ),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 14.5, height: 1.3, color: RunaColors.text)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(CupertinoIcons.arrow_up_right_square,
                  size: 18, color: RunaColors.goldText),
          ],
        ),
      ),
    );
  }
}

class _Program extends StatelessWidget {
  const _Program({required this.sessions});

  final List<Session> sessions;

  @override
  Widget build(BuildContext context) {
    return Panel(
      accent: false,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (var i = 0; i < sessions.length; i++) ...[
            if (i > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      sessions[i].timeLabel.isEmpty
                          ? '—'
                          : sessions[i].timeLabel,
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: RunaColors.goldText,
                      ),
                    ),
                  ),
                  Expanded(
                      child: Text(sessions[i].activity,
                          style: const TextStyle(fontSize: 14.5))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
