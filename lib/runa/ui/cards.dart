import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../models.dart';
import '../theme.dart';
import 'widgets.dart';

/// Estado de inscripción de un evento como etiqueta.
Tag registrationTag(EventItem event) {
  if (event.isPast)
    return const Tag(label: 'Finalizado', tone: TagTone.neutral);
  if (event.isToday)
    return const Tag(
        label: 'Hoy', tone: TagTone.danger, icon: CupertinoIcons.circle_fill);
  switch (event.window) {
    case RegistrationWindow.open:
      return const Tag(label: 'Inscripciones abiertas', tone: TagTone.ok);
    case RegistrationWindow.soon:
      return const Tag(label: 'Próximamente', tone: TagTone.info);
    case RegistrationWindow.closed:
      return const Tag(label: 'Inscripciones cerradas', tone: TagTone.warn);
    case RegistrationWindow.none:
      return const Tag(label: 'Próximo', tone: TagTone.neutral);
  }
}

/// Tarjeta de evento con portada (`.card` + `.card-media`).
class EventCard extends StatelessWidget {
  const EventCard(
      {super.key, required this.event, required this.onTap, this.onRegister});

  final EventItem event;
  final VoidCallback onTap;
  final VoidCallback? onRegister;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final favorite = state.isEventFavorite(event.id);
    return Panel(
      padding: EdgeInsets.zero,
      accent: false,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 8,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(kRunaRadius)),
                  child: ColoredBox(
                    color: RunaColors.ink,
                    child: Hero(
                      tag: 'runa-event-${event.id}',
                      child: RunaImage(
                          asset: event.cover,
                          decodeWidth: 720,
                          alignment: Alignment.topCenter),
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                        top: Radius.circular(kRunaRadius)),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x000d0900), Color(0xcc0d0900)],
                      stops: [0.35, 1],
                    ),
                  ),
                ),
                Positioned(left: 12, top: 12, child: registrationTag(event)),
                Positioned(
                  right: 4,
                  top: 4,
                  child: FavoriteButton(
                    active: favorite,
                    color: Colors.white,
                    semanticLabel: favorite
                        ? 'Quitar de favoritos'
                        : 'Guardar en favoritos',
                    onPressed: () => state.toggleEventFavorite(event.id),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (event.modality.isNotEmpty)
                              Text(
                                [event.game, event.modality]
                                    .where((s) => s.isNotEmpty)
                                    .join(' · ')
                                    .toUpperCase(),
                                style: const TextStyle(
                                  fontFamily: kDisplayFont,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  letterSpacing: 0.6,
                                  color: RunaColors.gold,
                                ),
                              ),
                            Text(
                              event.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: kDisplayFont,
                                fontWeight: FontWeight.w700,
                                fontSize: 21,
                                height: 1.05,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DateBlock(date: event.date, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoLine(
                        icon: CupertinoIcons.clock,
                        text: [
                          if (event.date != null)
                            formatWeekdayDate(event.date!)
                          else
                            event.rawDate,
                          event.timeLabelOrEmpty,
                        ].where((s) => s.isNotEmpty).join(' · '),
                      ),
                      InfoLine(
                          icon: CupertinoIcons.location,
                          text: event.place,
                          maxLines: 1),
                      InfoLine(
                          icon: CupertinoIcons.rosette,
                          text: event.prize,
                          maxLines: 1),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (event.registrationOpen) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: SlotsBar(event: event),
            ),
            if (onRegister != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Row(
                  children: [
                    if (event.closesOn != null)
                      Expanded(
                        child: Text(
                          'Cierre: ${formatLongDate(event.closesOn!)}',
                          style: const TextStyle(
                              fontSize: 12.5, color: RunaColors.muted),
                        ),
                      )
                    else
                      const Spacer(),
                    CutButton(
                        label: 'Inscribirme',
                        icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                        onPressed: onRegister),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Fila compacta de evento (listas de finalizados, accesos rápidos).
class EventRow extends StatelessWidget {
  const EventRow({super.key, required this.event, required this.onTap});

  final EventItem event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Panel(
      accent: false,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          DateBlock(date: event.date, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall),
                InfoLine(
                    icon: CupertinoIcons.location,
                    text: event.place,
                    maxLines: 1),
              ],
            ),
          ),
          const SizedBox(width: 8),
          registrationTag(event),
        ],
      ),
    );
  }
}

/// Tarjeta de noticia (`.news-grid .card`).
class NewsCard extends StatelessWidget {
  const NewsCard(
      {super.key, required this.item, required this.onTap, this.large = false});

  final NewsItem item;
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) {
    if (!large) {
      return Panel(
        accent: false,
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(
          children: [
            RunaImage(asset: item.image, width: 92, height: 76, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.tag.isNotEmpty)
                    Text(
                      item.tag.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        letterSpacing: 0.6,
                        color: RunaColors.goldText,
                      ),
                    ),
                  Text(item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 3),
                  Text(item.dateLabel,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Panel(
      accent: false,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(kRunaRadius)),
              child: RunaImage(asset: item.image, decodeWidth: 720),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (item.tag.isNotEmpty)
                      Flexible(child: Tag(label: item.tag, tone: TagTone.gold)),
                    const SizedBox(width: 10),
                    const Spacer(),
                    Flexible(
                      flex: 3,
                      child: Text(
                        item.dateLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(item.title,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(item.summary,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de resultado con campeón destacado.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.result, required this.onTap});

  final ResultItem result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final champion = result.champion;
    return Panel(
      padding: EdgeInsets.zero,
      accent: false,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 120,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(kRunaRadius)),
                  child: RunaImage(asset: result.cover, decodeWidth: 720),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                        top: Radius.circular(kRunaRadius)),
                    gradient: LinearGradient(
                        colors: [Color(0xee0d0900), Color(0x660d0900)]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        result.dateLabel.toUpperCase(),
                        style: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          letterSpacing: 0.6,
                          color: RunaColors.gold,
                        ),
                      ),
                      Text(
                        result.event,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 19,
                          height: 1.05,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (champion != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        gradient: RunaColors.goldGradient,
                        borderRadius: BorderRadius.circular(12)),
                    child: const Icon(CupertinoIcons.rosette,
                        color: RunaColors.ink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAMPEÓN',
                          style: TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                            letterSpacing: 0.6,
                            color: RunaColors.goldText,
                          ),
                        ),
                        Text(champion.team,
                            style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${champion.points}',
                        style: const TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 24,
                            height: 1),
                      ),
                      const Text('PTS',
                          style: TextStyle(
                              fontFamily: kDisplayFont,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: RunaColors.muted)),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Seguimiento de la inscripción: etapas con check y barra de progreso.
class StageTracker extends StatelessWidget {
  const StageTracker(
      {super.key, required this.registration, this.compact = false});

  final Registration registration;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final stages = registration.stages;
    final current = registration.stageStep;
    final logs = {for (final log in registration.history) log.stage: log};
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < stages.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= current ? RunaColors.gold : RunaColors.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'PASO ${current + 1} DE ${stages.length} · ${registration.stage.label.toUpperCase()}',
            style: const TextStyle(
              fontFamily: kDisplayFont,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              letterSpacing: -0.1,
              color: RunaColors.goldText,
            ),
          ),
        ],
      );
    }
    final paymentInReview = registration.payment?.inReview ?? false;
    return Column(
      children: [
        for (var i = 0; i < stages.length; i++)
          _StageRow(
            stage: stages[i],
            done: i < current,
            active: i == current,
            last: i == stages.length - 1,
            log: logs[stages[i]],
            review: stages[i] == RegistrationStage.payment && i == current && paymentInReview,
          ),
      ],
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow(
      {required this.stage,
      required this.done,
      required this.active,
      required this.last,
      this.log,
      this.review = false});

  final RegistrationStage stage;
  final bool done;
  final bool active;
  final bool last;
  final StageLog? log;

  /// Pago ya enviado, esperando que la organización lo verifique: se muestra como «en revisión», no como pendiente.
  final bool review;

  @override
  Widget build(BuildContext context) {
    final reached = done || active;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: done
                        ? RunaColors.gold
                        : (review
                            ? RunaColors.gold.withOpacity(0.22)
                            : (active ? RunaColors.ink : RunaColors.card)),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color:
                            reached ? RunaColors.gold : RunaColors.lineStrong,
                        width: 2),
                    boxShadow: active
                        ? [
                            BoxShadow(
                                color: RunaColors.gold.withOpacity(0.45),
                                blurRadius: 12)
                          ]
                        : null,
                  ),
                  child: Icon(
                    done
                        ? CupertinoIcons.checkmark
                        : (review
                            ? CupertinoIcons.clock_fill
                            : (active
                                ? CupertinoIcons.bolt_fill
                                : CupertinoIcons.circle)),
                    size: done || active ? 17 : 10,
                    color: done
                        ? RunaColors.ink
                        : (active ? RunaColors.gold : RunaColors.lineStrong),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: done ? RunaColors.gold : RunaColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (review ? 'Pago enviado' : stage.label).toUpperCase(),
                          style: TextStyle(
                            fontFamily: kDisplayFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 15.5,
                            letterSpacing: -0.1,
                            color: reached ? RunaColors.text : RunaColors.faint,
                          ),
                        ),
                      ),
                      if (log != null && log!.rawDate.isNotEmpty)
                        Text(log!.rawDate,
                            style: const TextStyle(
                                fontSize: 11.5, color: RunaColors.faint)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    review
                        ? 'Comprobante enviado · en revisión. Te confirmamos apenas lo verifiquemos.'
                        : (log?.note.isNotEmpty == true ? log!.note : stage.hint),
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: reached ? RunaColors.muted : RunaColors.faint),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icono y tono por tipo de aviso.
(IconData, TagTone) noticeStyle(NoticeKind kind) {
  switch (kind) {
    case NoticeKind.credentials:
      return (CupertinoIcons.lock_shield_fill, TagTone.gold);
    case NoticeKind.validation:
      return (CupertinoIcons.checkmark_seal_fill, TagTone.ok);
    case NoticeKind.schedule:
      return (CupertinoIcons.calendar_badge_plus, TagTone.info);
    case NoticeKind.result:
      return (CupertinoIcons.rosette, TagTone.gold);
    case NoticeKind.news:
      return (CupertinoIcons.speaker_2_fill, TagTone.info);
    case NoticeKind.general:
      return (CupertinoIcons.bell_fill, TagTone.neutral);
  }
}
