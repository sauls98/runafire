import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'runa/app_state.dart';
import 'runa/theme.dart';
import 'runa/ui/app_shell.dart';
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

  @override
  void initState() {
    super.initState();
    _state = AppState();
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
        debugShowCheckedModeBanner: false,
        title: 'Runa Fire',
        theme: buildRunaTheme(),
        home: const RunaRoot(),
        builder: (context, child) => RunaBackdrop(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
