import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../theme.dart';
import 'community_page.dart';
import 'events_page.dart';
import 'home_page.dart';
import 'my_registration_page.dart';
import 'notifications_page.dart';
import 'premium.dart';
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

void openNotifications(BuildContext context) => pushPage(context, const NotificationsPage());

void openSupport(BuildContext context) => pushPage(context, const SupportPage());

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
              message: state.error ?? 'No pudimos cargar el contenido de Runa Fire.',
              onRetry: () => state.refresh(force: true),
            ),
          ),
        ),
      );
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
        child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(animation), child: child),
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

class _AppShellState extends State<AppShell> {
  // Las pestañas se construyen la primera vez que se visitan y luego se
  // conservan (estado y scroll) sin volver a construir las demás.
  final Set<RunaTab> _visited = {RunaTab.home};
  ValueNotifier<RunaTab>? _controller;

  RunaTab get _tab => _controller?.value ?? RunaTab.home;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = RunaScope.of(context).tab;
    if (controller != _controller) {
      _controller?.removeListener(_onTab);
      _controller = controller..addListener(_onTab);
      _visited.add(controller.value);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() {
    if (!mounted) return;
    setState(() => _visited.add(_tab));
  }

  void _select(RunaTab tab) {
    if (tab == _tab) return;
    HapticFeedback.selectionClick();
    _controller?.value = tab;
  }

  Widget _page(RunaTab tab) {
    switch (tab) {
      case RunaTab.home:
        return const HomePage();
      case RunaTab.events:
        return const EventsPage();
      case RunaTab.registration:
        return const MyRegistrationPage();
      case RunaTab.results:
        return const ResultsPage();
      case RunaTab.community:
        return const CommunityPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final hasCredentials = state.primaryRegistration?.credentials.any((c) => c.published) ?? false;

    return PopScope(
        canPop: _tab == RunaTab.home,
        onPopInvoked: (didPop) {
          if (!didPop) _select(RunaTab.home);
        },
        child: Scaffold(
          extendBody: true,
          backgroundColor: RunaColors.paper,
          body: RunaBackdrop(
            child: IndexedStack(
              index: _tab.index,
              children: [
                for (final tab in RunaTab.values)
                  TickerMode(
                    enabled: tab == _tab,
                    child: _visited.contains(tab) ? _page(tab) : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: _GlassNavBar(
            current: _tab,
            onSelect: _select,
            badgeOn: hasCredentials ? RunaTab.registration : null,
          ),
        ),
    );
  }
}

/// Barra inferior flotante de cristal con indicador dorado que se desliza y
/// iconos que rebotan al seleccionarlos.
class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar({required this.current, required this.onSelect, this.badgeOn});

  final RunaTab current;
  final ValueChanged<RunaTab> onSelect;
  final RunaTab? badgeOn;

  static const _items = [
    (RunaTab.home, CupertinoIcons.house, CupertinoIcons.house_fill, 'Inicio'),
    (RunaTab.events, CupertinoIcons.gamecontroller, CupertinoIcons.gamecontroller_fill, 'Eventos'),
    (RunaTab.registration, CupertinoIcons.person_crop_rectangle, CupertinoIcons.person_crop_rectangle_fill, 'Inscripción'),
    (RunaTab.results, CupertinoIcons.rosette, CupertinoIcons.rosette, 'Resultados'),
    (RunaTab.community, CupertinoIcons.news, CupertinoIcons.news_solid, 'Noticias'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottom > 0 ? bottom : 12),
      child: Glass(
        radius: 30,
        opacity: 0.7,
        blur: 26,
        child: SizedBox(
          height: 66,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / _items.length;
              return Stack(
                children: [
                  // Píldora dorada que se desliza bajo la pestaña activa.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutBack,
                    left: slot * current.index + 6,
                    top: 7,
                    width: slot - 12,
                    height: 52,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: RunaColors.goldGradient,
                        boxShadow: [
                          BoxShadow(color: RunaColors.gold.withOpacity(0.45), blurRadius: 16, offset: const Offset(0, 6)),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final (tab, icon, activeIcon, label) in _items)
                        Expanded(
                          child: Semantics(
                            selected: tab == current,
                            button: true,
                            label: label,
                            excludeSemantics: true,
                            child: Pressable(
                              scale: 0.88,
                              onTap: () => onSelect(tab),
                              child: _NavItem(
                                icon: tab == current ? activeIcon : icon,
                                label: label,
                                active: tab == current,
                                badge: tab == badgeOn,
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
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active, required this.badge});

  final IconData icon;
  final String label;
  final bool active;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? RunaColors.ink : RunaColors.muted;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedScale(
          scale: active ? 1.12 : 1,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          child: Badge(
            isLabelVisible: badge,
            smallSize: 8,
            backgroundColor: RunaColors.danger,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(icon, key: ValueKey(icon), size: 23, color: color),
            ),
          ),
        ),
        const SizedBox(height: 3),
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(
            fontFamily: kDisplayFont,
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
            letterSpacing: 0.2,
            color: color,
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
        ),
      ],
    );
  }
}
