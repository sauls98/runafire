import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'event_detail_page.dart';
import 'feed_pages.dart';
import 'live_page.dart';
import 'news_detail_page.dart';
import 'photo_viewer_page.dart';
import 'squads_page.dart';
import 'result_detail_page.dart';
import 'widgets.dart';

/// Portada dentro de la app: bienvenida, aviso destacado, estado de la
/// inscripción, próximo evento y accesos a cada sección.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final content = state.content!;
    final next = content.nextEvent;
    final registration = state.primaryRegistration;
    final highlighted = state.highlightedNotice;
    final latestResult = content.results.isEmpty ? null : content.results.first;
    final photos = content.allPhotos;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: RunaTopBar(
        title: 'Inicio',
        showBrand: true,
        onNotifications: () => openNotifications(context),
        onSupport: () => openSupport(context),
      ),
      body: RefreshIndicator(
        color: RunaColors.ink,
        backgroundColor: RunaColors.gold,
        onRefresh: () async {
          final ok = await state.refresh(force: true);
          if (!ok && context.mounted) {
            showRunaSnack(context, 'Sin conexión: se muestra lo guardado en el teléfono.', error: true);
          }
        },
        edgeOffset: MediaQuery.paddingOf(context).top,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const TopInset(),
            _WelcomeHero(name: state.signedIn ? (state.account.session?.displayName ?? '') : ''),
            PageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (highlighted != null) ...[
                    const SizedBox(height: 16),
                    _HighlightedNotice(notice: highlighted),
                  ],
                  if (registration != null) ...[
                    const SizedBox(height: 16),
                    _RegistrationSummary(registration: registration),
                  ],
                  const HomeLiveBanner(),
                  const HomePromoCarousel(),
                  const HomeSocialStrip(),
                  const SizedBox(height: 24),
                  if (next != null) ...[
                    const SectionTitle(title: 'Próximo', accent: 'evento'),
                    _NextEventCard(event: next),
                    const SizedBox(height: 24),
                  ],
                  const SectionTitle(title: 'Accesos', accent: 'rápidos'),
                  const _QuickGrid(),
                  const SizedBox(height: 22),
                  StatStrip(
                    items: [
                      ('Eventos', '${content.upcoming.length}'),
                      ('Abiertos', '${content.openForRegistration.length}'),
                      ('Escuadras', '${content.events.fold<int>(0, (s, e) => s + (e.isPast ? 0 : (e.registered ?? 0)))}'),
                      ('Fotos', '${content.photoCount}'),
                    ],
                  ),
                  if (latestResult != null) ...[
                    const SizedBox(height: 26),
                    SectionTitle(
                      title: 'Último',
                      accent: 'resultado',
                      action: 'Todos',
                      onAction: () => ShellScope.go(context, RunaTab.results),
                    ),
                    ResultCard(
                      result: latestResult,
                      onTap: () => pushPage(context, ResultDetailPage(result: latestResult)),
                    ),
                  ],
                  if (content.news.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    SectionTitle(
                      title: 'Últimas',
                      accent: 'noticias',
                      action: 'Ver más',
                      onAction: () => ShellScope.go(context, RunaTab.community),
                    ),
                    for (final item in content.news.take(2)) ...[
                      NewsCard(item: item, onTap: () => pushPage(context, NewsDetailPage(item: item))),
                      const SizedBox(height: 10),
                    ],
                  ],
                  if (photos.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    SectionTitle(
                      title: 'Momentos',
                      accent: 'Runa',
                      action: 'Galería',
                      onAction: () => ShellScope.go(context, RunaTab.community),
                    ),
                  ],
                ],
              ),
            ),
            if (photos.isNotEmpty)
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: photos.length.clamp(0, 10),
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => SizedBox(
                    width: 118,
                    child: PhotoTile(
                      photo: photos[index],
                      favorite: state.isPhotoFavorite(photos[index].id),
                      onTap: () => pushPage(context, PhotoViewerPage(photos: photos, initialIndex: index)),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 30),
            const BrandFooter(),
            const BottomInset(extra: 0),
          ],
        ),
      ),
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final content = RunaScope.of(context).content!;
    final brand = content.brand;
    return Container(
      decoration: const BoxDecoration(
        color: RunaColors.soft,
        image: DecorationImage(
          image: AssetImage('assaets/runa/web/runa-header-m.jpg'),
          colorFilter: ColorFilter.mode(Color(0x99000000), BlendMode.darken),
          fit: BoxFit.cover,
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xf50a0907), Color(0xc00a0907), Color(0x660a0907)],
            stops: [0, 0.6, 1],
          ),
        ),
        child: PageBody(
          padding: const EdgeInsets.fromLTRB(18, 20, 0, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (name.isEmpty ? brand.welcome : 'Hola, $name'),
                        style: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.6,
                          color: RunaColors.goldText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        brand.tagline,
                        style: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w800,
                          fontSize: 30,
                          height: 1.05,
                          letterSpacing: -1.1,
                          color: RunaColors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        content.introduction.isEmpty ? brand.origin : content.introduction,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: RunaColors.muted, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Padding(
                padding: EdgeInsets.only(right: 16, bottom: 18),
                child: RunaImage(
                  asset: kRunaEmblemLarge,
                  width: 104,
                  height: 104,
                  fit: BoxFit.contain,
                  decodeWidth: 312,
                  semanticLabel: 'Emblema Runa Fire',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightedNotice extends StatelessWidget {
  const _HighlightedNotice({required this.notice});

  final AppNotice notice;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final (icon, tone) = noticeStyle(notice.kind);
    return NoticeBox(
      icon: icon,
      tone: tone,
      title: notice.title,
      message: notice.message,
      onTap: () {
        state.account.markNoticesRead([notice.id]);
        final personal = notice.kind == NoticeKind.credentials ||
            notice.kind == NoticeKind.validation ||
            notice.kind == NoticeKind.schedule;
        if (personal) {
          ShellScope.go(context, RunaTab.registration);
        } else {
          openNotifications(context);
        }
      },
    );
  }
}

class _RegistrationSummary extends StatelessWidget {
  const _RegistrationSummary({required this.registration});

  final Registration registration;

  @override
  Widget build(BuildContext context) {
    final published = registration.credentials.where((c) => c.published).length;
    return Panel(
      onTap: () => ShellScope.go(context, RunaTab.registration),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MI INSCRIPCIÓN',
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        letterSpacing: 0.6,
                        color: RunaColors.goldText,
                      ),
                    ),
                    Text(registration.team, style: Theme.of(context).textTheme.titleMedium),
                    Text(registration.eventName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (published > 0)
                Tag(label: '$published sala${published == 1 ? '' : 's'}', tone: TagTone.gold, icon: CupertinoIcons.lock_shield_fill),
            ],
          ),
          const SizedBox(height: 14),
          StageTracker(registration: registration, compact: true),
        ],
      ),
    );
  }
}

class _NextEventCard extends StatelessWidget {
  const _NextEventCard({required this.event});

  final EventItem event;

  @override
  Widget build(BuildContext context) {
    return InkPanel(
      padding: EdgeInsets.zero,
      onTap: () => pushPage(context, EventDetailPage(event: event)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(kRunaRadius - 1)),
                  child: RunaImage(asset: event.cover, decodeWidth: 720, alignment: Alignment.topCenter),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x000d0900), Color(0xff0d0900)],
                      stops: [0.2, 1],
                    ),
                  ),
                ),
                Positioned(left: 14, top: 12, child: registrationTag(event)),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 6,
                  child: Text(
                    event.name,
                    maxLines: 2,
                    style: const TextStyle(
                      fontFamily: kDisplayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      height: 1.02,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoLine(icon: CupertinoIcons.location, text: event.place, dark: true, maxLines: 1),
                InfoLine(icon: CupertinoIcons.rosette, text: event.prize, dark: true, maxLines: 1),
                if (event.startsAt != null) ...[
                  const SizedBox(height: 14),
                  CountdownBlocks(target: event.startsAt!),
                ],
                if (event.registrationOpen) ...[
                  const SizedBox(height: 14),
                  SlotsBar(event: event, dark: true),
                  const SizedBox(height: 14),
                  CutButton(
                    label: 'Inscribir mi escuadra',
                    icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                    expand: true,
                    onPressed: () => openSquadRegistration(context),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid();

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final items = [
      (CupertinoIcons.person_crop_circle_badge_checkmark, 'Inscripciones', '${state.content!.openForRegistration.length} abiertas',
          () => ShellScope.go(context, RunaTab.events)),
      (CupertinoIcons.person_crop_rectangle_fill, 'Mi estado', state.primaryRegistration?.stage.label ?? 'Ingresa para ver',
          () => ShellScope.go(context, RunaTab.registration)),
      (CupertinoIcons.rosette, 'Resultados', '${state.content!.results.length} eventos',
          () => ShellScope.go(context, RunaTab.results)),
      (CupertinoIcons.headphones, 'Soporte', 'Escríbenos', () => openSupport(context)),
    ];
    return GridView.count(
      // Sin el relleno de MediaQuery (barra translúcida) que GridView añade solo.
      padding: EdgeInsets.zero,
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.05,
      children: [
        for (final (icon, title, subtitle, onTap) in items)
          Panel(
            accent: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            onTap: onTap,
            child: Row(
              children: [
                AppIcon(icon: icon, size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.1),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: RunaColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
