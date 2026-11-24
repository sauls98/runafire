import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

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
      : _client = client ?? GoogleSignIn(scopes: const ['email', 'profile']);

  final GoogleSignIn _client;

  /// Devuelve `null` si el usuario cerró el selector de cuentas.
  Future<GoogleAccountInfo?> signIn() async {
    try {
      final account = await _client.signIn();
      if (account == null) return null;
      String? idToken;
      try {
        idToken = (await account.authentication).idToken;
      } catch (_) {
        // El token solo hace falta al conectar la API.
      }
      return GoogleAccountInfo(
        email: account.email,
        name: (account.displayName ?? '').trim().isEmpty ? account.email.split('@').first : account.displayName!.trim(),
        photoUrl: account.photoUrl,
        idToken: idToken,
      );
    } on PlatformException catch (error) {
      // Código 10 (DEVELOPER_ERROR): SHA-1 o client ID no configurados.
      final config = error.code == 'sign_in_failed' && (error.message ?? '').contains('10');
      throw GoogleAuthException(
        config
            ? 'El inicio con Google aún no está configurado para esta app. Usa la cuenta de prueba por ahora.'
            : 'No pudimos iniciar sesión con Google. Revisa tu conexión e inténtalo de nuevo.',
      );
    } on MissingPluginException {
      throw const GoogleAuthException('El inicio con Google no está disponible en este dispositivo.');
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
