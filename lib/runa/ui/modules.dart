import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'discover_page.dart';
import 'friends_page.dart';
import 'login_page.dart';
import 'social_profile_page.dart';
import 'widgets.dart';

/// Fila de secciones de un módulo (píldoras). Cambia el destino dentro del mismo módulo.
class _Sections extends StatelessWidget {
  const _Sections({required this.items, this.dark = true});

  final List<(RunaTab, IconData, String, int)> items;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    return ValueListenableBuilder<RunaTab>(
      valueListenable: state.tab,
      builder: (context, current, _) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Row(children: [
          for (final (tab, icon, label, badge) in items)
            Expanded(
              child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _Pill(
                key: ValueKey('section-${tab.name}'),
                icon: icon,
                label: badge > 0 ? '$label ($badge)' : label,
                selected: current == tab,
                dark: dark,
                onTap: () {
                  if (current == tab) return;
                  HapticFeedback.selectionClick();
                  state.tab.value = tab;
                },
              ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.icon, required this.label, required this.selected, required this.onTap, this.dark = true});

  final bool dark;

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? (dark ? RunaColors.gold : RunaColors.ink) : (dark ? Colors.white.withOpacity(0.14) : Colors.white.withOpacity(0.85)),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? (dark ? RunaColors.gold : RunaColors.ink) : (dark ? Colors.white24 : RunaColors.ink.withOpacity(0.1))),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: selected ? (dark ? RunaColors.ink : RunaColors.gold) : (dark ? Colors.white : RunaColors.ink)),
              const SizedBox(width: 6),
              Text(label, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: selected ? (dark ? RunaColors.ink : Colors.white) : (dark ? Colors.white : RunaColors.ink))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Competir: Eventos · Mi inscripción · Resultados.
class CompeteSections extends StatelessWidget {
  const CompeteSections({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final open = state.content?.openForRegistration.length ?? 0;
    return _Sections(items: [
      (RunaTab.events, CupertinoIcons.gamecontroller_fill, 'Torneos', open),
      (RunaTab.registration, CupertinoIcons.person_crop_rectangle_fill, 'Inscripción', 0),
      (RunaTab.room, CupertinoIcons.lock_shield_fill, 'Sala', 0),
      (RunaTab.results, CupertinoIcons.rosette, 'Resultados', 0),
    ]);
  }
}

/// Comunidad: Noticias y fotos · Amigos y chats.
class CommunitySections extends StatelessWidget {
  const CommunitySections({super.key, this.dark = true});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    return _Sections(dark: dark, items: [
      (RunaTab.feed, CupertinoIcons.play_rectangle_fill, 'Para ti', 0),
      (RunaTab.challenges, CupertinoIcons.rosette, 'Retos', 0),
      (RunaTab.friends, CupertinoIcons.chat_bubble_2_fill, 'Chats', state.activity.friendsBadge),
      (RunaTab.community, CupertinoIcons.news_solid, 'Noticias', 0),
    ]);
  }
}

/// Match: el botón central. Descubre jugadores compatibles (escuadra, amigos, competir).
class MatchPage extends StatelessWidget {
  const MatchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final signedIn = (state.account.session?.apiToken ?? '').isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: RunaColors.ink,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleSpacing: 16,
        title: Row(children: [
          const Icon(CupertinoIcons.flame_fill, color: RunaColors.gold),
          const SizedBox(width: 8),
          ShaderMask(
            shaderCallback: (rect) => RunaColors.goldGradient.createShader(rect),
            child: const Text('Match', style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w900, fontSize: 21, color: Colors.white, letterSpacing: 0.5)),
          ),
        ]),
        actions: [
          if (signedIn)
            IconButton(
              key: const ValueKey('match-add-friends'),
              tooltip: 'Agregar amigos',
              icon: const Icon(CupertinoIcons.person_add_solid, color: Colors.white),
              onPressed: () => showAddFriends(context),
            ),
          if (signedIn)
            IconButton(
              key: const ValueKey('match-my-profile'),
              tooltip: 'Editar mi perfil',
              icon: const Icon(CupertinoIcons.person_crop_circle_fill, color: RunaColors.gold),
              onPressed: () => pushPage(context, const MySocialProfilePage()),
            ),
          IconButton(
            tooltip: 'Notificaciones',
            icon: Badge(isLabelVisible: state.unreadNotices > 0, label: Text('${state.unreadNotices}'), child: const Icon(CupertinoIcons.bell, color: Colors.white)),
            onPressed: () => openNotifications(context),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [RunaColors.ink, Color(0xff1f180a), RunaColors.paper], stops: [0, 0.35, 1]),
        ),
        child: signedIn
            ? const Padding(padding: EdgeInsets.only(top: 6), child: DiscoverView())
            : PageBody(
                child: EmptyState(
                  icon: CupertinoIcons.flame_fill,
                  title: 'Encuentra tu escuadra',
                  message: 'Ingresa con Gmail para descubrir jugadores compatibles por rango, rol, horario, gustos y cercanía.',
                  actionLabel: 'Ingresar',
                  onAction: () => pushPage(context, const LoginPage()),
                ),
              ),
      ),
    );
  }
}

