import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Local preview state. Remote synchronization is intentionally pending.
class RunaStore extends ChangeNotifier {
  static const channel = MethodChannel('runafire/local');
  Map<String, dynamic> state = {};
  bool persistent = true;
  String? error;
  Future<void> load() async {
    try {
      final raw = await channel.invokeMethod<String>('read');
      if (raw != null) state = jsonDecode(raw) as Map<String, dynamic>;
    } on MissingPluginException {
      persistent = false;
    } catch (_) {
      error = 'No se pudo recuperar el almacenamiento local.';
    }
    notifyListeners();
  }

  Future<bool> save(String key, dynamic value) async {
    final next = {...state, key: value};
    try {
      if (persistent) {
        await channel.invokeMethod<void>('write', jsonEncode(next));
      }
      state = next;
      error = null;
      notifyListeners();
      return true;
    } catch (_) {
      error = 'No se pudo guardar. Intenta de nuevo.';
      notifyListeners();
      return false;
    }
  }
}
