import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lo que devuelve «Iniciar sesión con Apple» (el nombre y el correo solo llegan la primera vez).
class AppleAccountInfo {
  const AppleAccountInfo({required this.identityToken, this.name = '', this.email = ''});

  final String identityToken;
  final String name;
  final String email;
}

class AppleAuthException implements Exception {
  const AppleAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// «Iniciar sesión con Apple» por un canal nativo (ios/Runner/AppDelegate.swift), solo en iPhone.
class AppleAuth {
  const AppleAuth();

  static const _channel = MethodChannel('runa/apple_sign_in');

  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// null si el jugador cancela.
  Future<AppleAccountInfo?> signIn() async {
    if (!supported) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('signIn');
      if (raw == null) return null;
      final token = (raw['identityToken'] ?? '').toString();
      if (token.isEmpty) throw const AppleAuthException('Apple no entregó la sesión. Inténtalo de nuevo.');
      return AppleAccountInfo(identityToken: token, name: (raw['name'] ?? '').toString().trim(), email: (raw['email'] ?? '').toString().trim());
    } on PlatformException catch (error) {
      throw AppleAuthException(error.message?.isNotEmpty == true ? 'No pudimos iniciar con Apple: ${error.message}' : 'No pudimos iniciar con Apple. Inténtalo de nuevo.');
    } on MissingPluginException {
      throw const AppleAuthException('Actualiza la app para iniciar con Apple.');
    }
  }
}
