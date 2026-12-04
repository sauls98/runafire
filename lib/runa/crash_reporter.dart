import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import 'app_version.dart';
import 'runa_api.dart';

/// Avisa al servidor (panel «Errores de la app») cuando algo falla en la app: pantallas rotas y errores sin atrapar.
/// No envía datos personales (solo versión, plataforma, mensaje y pila). Como máximo 8 por sesión y sin repetir.
class CrashReporter {
  CrashReporter._();

  static final _sent = <String>{};
  static RunaApi? _api;

  static void install(RunaApi api) {
    _api = api;
    if (kDebugMode) return;
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      report(details.exception, details.stack, context: details.context?.toDescription() ?? details.library ?? '');
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack, context: 'sin atrapar');
      return true;
    };
  }

  static void report(Object error, StackTrace? stack, {String context = ''}) {
    final api = _api;
    if (api == null) return;
    final message = error.toString();
    // Los cortes de red no son errores de la app.
    if (message.contains('SocketException') || message.contains('HandshakeException') || message.contains('Connection closed') || message.contains('Connection reset by peer')) return;
    // Imágenes del servidor que no cargan (avatar/comunidad borrados o caídos): es red, no un fallo de la app.
    if ((message.contains('HttpException') || message.contains('ClientException')) && message.contains('/storage/')) return;
    // El recortador de fotos (crop_your_image) lanza InvalidRectError con una selección degenerada; se maneja en pantalla.
    if (message.contains('InvalidRectError')) return;
    final key = '${message.hashCode}|${context.hashCode}';
    if (_sent.length >= 8 || !_sent.add(key)) return;
    String platform = 'otra';
    try {
      platform = Platform.isAndroid ? 'android' : (Platform.isIOS ? 'ios' : Platform.operatingSystem);
    } catch (_) {}
    api.reportError(message: message, stack: stack?.toString() ?? '', version: kAppVersion, platform: platform, context: context);
  }
}
