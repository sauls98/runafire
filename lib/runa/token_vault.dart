import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda el token de sesión en el almacenamiento cifrado del sistema
/// (Keystore en Android, Keychain en iOS) en vez de `SharedPreferences`.
///
/// Si la plataforma no lo soporta (pruebas, escritorio sin llavero) los
/// métodos lanzan y el llamador conserva el token en el almacenamiento normal.
class TokenVault {
  TokenVault({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  static const _key = 'runa.account.token';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _key);

  Future<void> write(String token) => _storage.write(key: _key, value: token);

  Future<void> clear() => _storage.delete(key: _key);
}
