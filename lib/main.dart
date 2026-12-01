import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'runa/app_state.dart';
import 'runa/crash_reporter.dart';
import 'runa/theme.dart';
import 'runa/ui/app_shell.dart';
import 'runa/ui/groups_page.dart';
import 'runa/ui/notifications_page.dart';
import 'runa/ui/squads_page.dart';
import 'runa/ui/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: RunaColors.ink,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const RunaFire());
}

class RunaFire extends StatefulWidget {
  const RunaFire({super.key});

  @override
  State<RunaFire> createState() => _RunaFireState();
}

class _RunaFireState extends State<RunaFire> {
  late final AppState _state;
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _state = AppState();
    CrashReporter.install(_state.api);
    // Al tocar una notificación push: abre el grupo o los avisos.
    _state.push.onOpen = (data) {
      final nav = _navigator.currentState;
      if (nav == null) return;
      final group = int.tryParse(data['grupo_id'] ?? '');
      final squad = data['tipo'] == 'squad_invite' || data['tipo'] == 'squad';
      nav.push(MaterialPageRoute<void>(
        builder: (_) => group != null && data['tipo'] == 'grupo'
            ? GroupChatPage(groupId: group, name: 'Grupo')
            : squad
                ? const SquadsPage()
                : const NotificationsPage(),
      ));
    };
    unawaited(_state.init());
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RunaScope(
      state: _state,
      child: MaterialApp(
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        title: 'Runa Fire',
        theme: buildRunaTheme(),
        home: const RunaRoot(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          final reduce = RunaScope.of(context).reduceMotion;
          return MediaQuery(
            data: reduce ? media.copyWith(disableAnimations: true) : media,
            child: RunaBackdrop(child: child ?? const SizedBox.shrink()),
          );
        },
      ),
    );
  }
}
