import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'crash_reporter.dart';
import 'runa_api.dart';

/// Resultado del inicio de sesión con Google.
class GoogleAccountInfo {
  const GoogleAccountInfo({required this.email, required this.name, this.photoUrl, this.idToken});

  final String email;
  final String name;
  final String? photoUrl;

  /// Token para validar la sesión en la API de Runa Fire (pendiente):
  /// `POST /api/app/login/google { id_token }`.
  final String? idToken;
}

class GoogleAuthException implements Exception {
  const GoogleAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Inicio de sesión con la cuenta de Gmail del jugador.
///
/// Requiere configurar el proyecto en Firebase/Google Cloud con el
/// `applicationId` y la huella SHA-1 de la firma de la app.
class GoogleAuthService {
  GoogleAuthService({GoogleSignIn? client})
      : _client = client ??
            GoogleSignIn(
              scopes: const ['email', 'profile'],
              // Con el client ID web, Google entrega el id_token que valida el servidor de Runa Fire.
              serverClientId: RunaApiConfig.googleServerClientId.isEmpty ? null : RunaApiConfig.googleServerClientId,
            );

  final GoogleSignIn _client;

  /// Devuelve `null` si el usuario cerró el selector de cuentas.
  Future<GoogleAccountInfo?> signIn() async {
    try {
      // Sesión anterior guardada (p. ej. tras reinstalar en iPhone, o una cuenta vieja): se limpia para pedir una
      // nueva y poder elegir otra cuenta.
      try {
        await _client.signOut();
      } catch (_) {}
      final account = await _client.signIn();
      if (account == null) return null;
      var idToken = await _idToken(account);
      // Recién instalada, la primera vez Google a veces no entrega el token: se limpia la caché y se pide de nuevo.
      if (idToken == null || idToken.isEmpty) {
        try {
          await account.clearAuthCache();
        } catch (_) {}
        idToken = await _idToken(account);
      }
      if (idToken == null || idToken.isEmpty) {
        final silent = await _client.signInSilently(suppressErrors: true);
        if (silent != null) idToken = await _idToken(silent);
      }
      if (idToken == null || idToken.isEmpty) {
        CrashReporter.report('Google sin id_token', null, context: 'login-google');
      }
      return GoogleAccountInfo(
        email: account.email,
        name: (account.displayName ?? '').trim().isEmpty ? account.email.split('@').first : account.displayName!.trim(),
        photoUrl: account.photoUrl,
        idToken: idToken,
      );
    } on PlatformException catch (error) {
      final code = googleErrorCode(error);
      // 12501: el jugador cerró la ventana de Google.
      if (code == '12501' || error.code == 'sign_in_canceled') return null;
      CrashReporter.report('Google ${error.code} ${error.message ?? ''}', null, context: 'login-google');
      final suffix = code.isEmpty ? '' : ' (código $code)';
      if (code == '7' || error.code == 'network_error') {
        throw GoogleAuthException('Sin conexión con Google. Revisa tu internet e inténtalo de nuevo.$suffix');
      }
      if (code == '10') {
        throw GoogleAuthException('Google no reconoce esta instalación de la app. Instálala desde runafire2026.com/app o Google Play e inténtalo de nuevo.$suffix');
      }
      throw GoogleAuthException('No pudimos iniciar sesión con Google. Cierra la app, ábrela e inténtalo de nuevo.$suffix');
    } on MissingPluginException {
      throw const GoogleAuthException('El inicio con Google no está disponible en este dispositivo.');
    }
  }

  Future<String?> _idToken(GoogleSignInAccount account) async {
    try {
      return (await account.authentication).idToken;
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    try {
      await _client.signOut();
    } catch (_) {
      // Sin sesión de Google activa.
    }
  }
}

/// Código numérico de Google (10 = configuración, 7 = red, 12500 = error de Google, 12501 = cancelado).
String googleErrorCode(PlatformException error) {
  final text = error.message ?? '';
  final match = RegExp(r'ApiException: (\d+)').firstMatch(text) ?? RegExp(r'^(\d+)').firstMatch(text.trim());
  return match?.group(1) ?? '';
}
