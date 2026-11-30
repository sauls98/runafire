import 'dart:async';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../theme.dart';
import 'community_page.dart';
import 'events_page.dart';
import 'feed_pages.dart';
import 'home_page.dart';
import 'my_registration_page.dart';
import 'links.dart';
import 'modules.dart';
import 'notifications_page.dart';
import 'platform_pages.dart';
import 'premium.dart';
import 'profile_page.dart';
import 'results_page.dart';
import 'support_page.dart';
import 'welcome_page.dart';
import 'widgets.dart';

/// Navegación compartida: cualquier pantalla (también las abiertas encima
/// de las pestañas) puede volver al shell y cambiar de pestaña.
class ShellScope {
  const ShellScope._();

  static void go(BuildContext context, RunaTab tab) {
    final state = RunaScope.of(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    state.tab.value = tab;
  }
}

void openNotifications(BuildContext context) =>
    pushPage(context, const NotificationsPage());

void openSupport(BuildContext context) =>
    pushPage(context, const SupportPage());

/// Raíz: arranque → portada de bienvenida (sin sesión) → pestañas.
class RunaRoot extends StatefulWidget {
  const RunaRoot({super.key});

  @override
  State<RunaRoot> createState() => _RunaRootState();
}

class _RunaRootState extends State<RunaRoot> {
  bool _guest = false;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    // El splash se ve al menos lo que dura su animación de entrada.
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);

    final Widget page;
    if (!_splashDone || (state.content == null && state.loading)) {
      page = const RunaSplash(key: ValueKey('splash'));
    } else if (state.content == null) {
      page = Scaffold(
        key: const ValueKey('error'),
        body: SafeArea(
          child: PageBody(
            child: ErrorState(
              message:
                  state.error ?? 'No pudimos cargar el contenido de Runa Fire.',
              onRetry: () => state.refresh(force: true),
            ),
          ),
        ),
      );
    } else if (state.updateRequired) {
      page = _UpdateRequired(key: const ValueKey('update'), url: state.updateUrl);
    } else if (!state.signedIn && !_guest) {
      page = WelcomePage(
        key: const ValueKey('welcome'),
        onGuest: () {
          state.account.markWelcomeSeen();
          setState(() => _guest = true);
        },
      );
    } else {
      page = const AppShell(key: ValueKey('shell'));
    }

    // Fundido + leve zoom entre splash, portada y app (transición tipo iOS).
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
            scale: Tween(begin: 0.98, end: 1.0).animate(animation),
            child: child),
      ),
      child: page,
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

/// 5 módulos: Inicio · Competir · Match (botón central) · Comunidad · Perfil.
/// Cada destino se construye la primera vez que se visita y luego conserva su estado y scroll.
class _AppShellState extends State<AppShell> {
  final Set<RunaTab> _visited = {RunaTab.home};
  ValueNotifier<RunaTab>? _controller;
  RunaTab _lastCompete = RunaTab.events;
  RunaTab _lastCommunity = RunaTab.feed;
  /// Un controlador por módulo: tocar otra vez la pestaña activa sube la lista al inicio (gesto de iOS).
  final Map<RunaModule, ScrollController> _scrolls = {for (final m in RunaModule.values) m: ScrollController()};

  RunaTab get _tab => _controller?.value ?? RunaTab.home;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = RunaScope.of(context).tab;
    if (controller != _controller) {
      _controller?.removeListener(_onTab);
      _controller = controller..addListener(_onTab);
      _remember(controller.value);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTab);
    for (final c in _scrolls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _remember(RunaTab tab) {
    _visited.add(tab);
    if (tab.module == RunaModule.compete) _lastCompete = tab;
    if (tab.module == RunaModule.community) _lastCommunity = tab;
  }

  void _onTab() {
    if (!mounted) return;
    setState(() => _remember(_tab));
  }

  void _selectModule(RunaModule module) {
    final target = switch (module) {
      RunaModule.home => RunaTab.home,
      RunaModule.compete => _lastCompete,
      RunaModule.match => RunaTab.match,
      RunaModule.community => _lastCommunity,
      RunaModule.profile => RunaTab.profile,
    };
    if (target == _tab) {
      _scrollToTop(module);
      return;
    }
    HapticFeedback.selectionClick();
    _controller?.value = target;
  }

  void _scrollToTop(RunaModule module) {
    final controller = _scrolls[module];
    if (controller == null || !controller.hasClients) return;
    HapticFeedback.lightImpact();
    for (final position in controller.positions.toList()) {
      if (position.pixels > 0) {
        unawaited(position.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic));
      }
    }
  }

  Widget _lazy(RunaTab tab, Widget Function() build) =>
      _visited.contains(tab) ? build() : const SizedBox.shrink();

  Widget _stack(List<(RunaTab, Widget Function())> pages, RunaTab current) => IndexedStack(
        index: pages.indexWhere((p) => p.$1 == current).clamp(0, pages.length - 1),
        children: [
          for (final (tab, build) in pages) TickerMode(enabled: tab == current, child: _lazy(tab, build)),
        ],
      );

  Widget _module(RunaModule module) {
    switch (module) {
      case RunaModule.home:
        return const HomePage();
      case RunaModule.compete:
        return _stack([
          (RunaTab.events, () => const EventsPage()),
          (RunaTab.registration, () => const MyRegistrationPage()),
          (RunaTab.room, () => const RoomPage()),
          (RunaTab.results, () => const ResultsPage()),
        ], _lastCompete);
      case RunaModule.match:
        return const MatchPage();
      case RunaModule.community:
        return _stack([
          (RunaTab.feed, () => const ForYouPage()),
          (RunaTab.challenges, () => const ChallengesPage()),
          (RunaTab.friends, () => const ChatsPage()),
          (RunaTab.community, () => const CommunityPage()),
        ], _lastCommunity);
      case RunaModule.profile:
        return const ProfilePage();
    }
  }

  bool _moduleVisited(RunaModule module) => _visited.any((t) => t.module == module);

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final hasCredentials =
        state.primaryRegistration?.credentials.any((c) => c.published) ?? false;
    final current = _tab.module;

    return PopScope(
      canPop: _tab == RunaTab.home,
      onPopInvoked: (didPop) {
        if (!didPop) _selectModule(RunaModule.home);
      },
      child: Scaffold(
        extendBody: true,
        backgroundColor: RunaColors.paper,
        body: RunaBackdrop(
          child: IndexedStack(
            index: current.index,
            children: [
              for (final module in RunaModule.values)
                TickerMode(
                  enabled: module == current,
                  child: _moduleVisited(module)
                      ? PrimaryScrollController(controller: _scrolls[module]!, child: _module(module))
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        bottomNavigationBar: _GlassNavBar(
          current: current,
          onSelect: _selectModule,
          badges: {
            if (hasCredentials) RunaModule.compete,
            // Solicitudes de amistad por responder o mensajes sin leer.
            if (state.activity.friendsBadge > 0) RunaModule.community,
          },
        ),
      ),
    );
  }
}

/// Barra inferior flotante de cristal: 4 pestañas con píldora que se desliza y, al centro, el botón dorado de Match.
class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar(
      {required this.current, required this.onSelect, this.badges = const {}});

  final RunaModule current;
  final ValueChanged<RunaModule> onSelect;
  final Set<RunaModule> badges;

  static const _items = [
    (RunaModule.home, CupertinoIcons.house, CupertinoIcons.house_fill, 'Inicio'),
    (RunaModule.compete, CupertinoIcons.gamecontroller, CupertinoIcons.gamecontroller_fill, 'Competir'),
    (RunaModule.match, CupertinoIcons.flame, CupertinoIcons.flame_fill, 'Match'),
    (RunaModule.community, CupertinoIcons.person_3, CupertinoIcons.person_3_fill, 'Comunidad'),
    (RunaModule.profile, CupertinoIcons.person_crop_circle, CupertinoIcons.person_crop_circle_fill, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final tokens = RunaThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottom > 0 ? bottom : 12),
      child: SizedBox(
        height: 80,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Glass(
              radius: 30,
              opacity: 0.7,
              blur: tokens.glassBlur,
              child: SizedBox(
                height: 66,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slot = constraints.maxWidth / _items.length;
                    return Stack(
                      children: [
                        // Píldora que se desliza bajo la pestaña activa (en MATCH se ilumina el botón central).
                        AnimatedPositioned(
                          duration: reduceMotion ? Duration.zero : tokens.expandDuration,
                          curve: Curves.easeOutBack,
                          left: slot * current.index + 6,
                          top: 7,
                          width: slot - 12,
                          height: 52,
                          child: AnimatedOpacity(
                            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                            opacity: current == RunaModule.match ? 0 : 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(26),
                                color: RunaColors.goldSoft,
                                border: Border.all(color: RunaColors.gold.withOpacity(0.35), width: 0.8),
                                boxShadow: [
                                  BoxShadow(color: RunaColors.ink.withOpacity(0.08), blurRadius: 14, offset: const Offset(0, 4)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (final (module, icon, activeIcon, label) in _items)
                              Expanded(
                                child: module == RunaModule.match
                                    ? const SizedBox.shrink()
                                    : Semantics(
                                        selected: module == current,
                                        button: true,
                                        label: label,
                                        excludeSemantics: true,
                                        child: Pressable(
                                          key: ValueKey('nav-${module.name}'),
                                          scale: 0.88,
                                          onTap: () => onSelect(module),
                                          child: _NavItem(
                                            icon: module == current ? activeIcon : icon,
                                            label: label,
                                            active: module == current,
                                            badge: badges.contains(module),
                                          ),
                                        ),
                                      ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            // Botón central Match (sobresale de la barra).
            Positioned(
              top: 0,
              child: Semantics(
                button: true,
                selected: current == RunaModule.match,
                label: 'Match',
                excludeSemantics: true,
                child: Pressable(
                  key: const ValueKey('nav-match'),
                  scale: 0.9,
                  onTap: () => onSelect(RunaModule.match),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    AnimatedContainer(
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RunaColors.goldGradient,
                        border: Border.all(color: current == RunaModule.match ? RunaColors.ink : RunaColors.paper, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: RunaColors.gold.withOpacity(current == RunaModule.match ? 0.7 : 0.4),
                            blurRadius: current == RunaModule.match ? 22 : 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(CupertinoIcons.flame_fill, color: RunaColors.ink, size: 28),
                    ),
                    const SizedBox(height: 2),
                    Text('MATCH',
                        style: TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                          letterSpacing: 0.6,
                          color: current == RunaModule.match ? RunaColors.gold : RunaColors.muted,
                        )),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(
      {required this.icon,
      required this.label,
      required this.active,
      required this.badge});

  final IconData icon;
  final String label;
  final bool active;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? RunaColors.gold : RunaColors.muted;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final motionDuration = reduceMotion
        ? Duration.zero
        : RunaThemeTokens.of(context).microDuration;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedScale(
          scale: active ? 1.06 : 1,
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          child: Badge(
            isLabelVisible: badge,
            smallSize: 8,
            backgroundColor: RunaColors.danger,
            child: AnimatedSwitcher(
              duration: motionDuration,
              child: Icon(icon, key: ValueKey(icon), size: 23, color: color),
            ),
          ),
        ),
        const SizedBox(height: 3),
        AnimatedDefaultTextStyle(
          duration: motionDuration,
          style: TextStyle(
            fontFamily: kDisplayFont,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            fontSize: 10.5,
            letterSpacing: -0.1,
            color: color,
          ),
          // El nombre se achica para caber en su espacio (nombres largos o letra grande del teléfono).
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling),
            ),
          ),
        ),
      ],
    );
  }
}

/// El servidor pide una versión más nueva: la app anterior ya no es compatible.
class _UpdateRequired extends StatelessWidget {
  const _UpdateRequired({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RunaColors.ink,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset(kRunaEmblem, width: 110, height: 110),
            const SizedBox(height: 24),
            const Text('Actualiza RUNA FIRE', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            const Text('Hay una versión nueva con mejoras importantes. Actualízala para seguir usando la app.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.4)),
            const SizedBox(height: 26),
            if (url.isNotEmpty)
              GradientButton(
                label: 'Actualizar ahora',
                leading: const Icon(CupertinoIcons.arrow_down_circle_fill, color: Colors.white),
                onPressed: () => openPhotoDownload(url),
              ),
          ]),
        ),
      ),
    );
  }
}
