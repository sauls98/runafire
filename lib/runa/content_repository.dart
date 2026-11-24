import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

enum ContentOrigin { cache, remote, bundled }

extension ContentOriginLabel on ContentOrigin {
  String get label {
    switch (this) {
      case ContentOrigin.cache:
        return 'Guardado en el dispositivo';
      case ContentOrigin.remote:
        return 'Actualizado desde la nube';
      case ContentOrigin.bundled:
        return 'Contenido incluido en la app';
    }
  }

  bool get isLive => this == ContentOrigin.remote;
}

class ContentSnapshot {
  const ContentSnapshot({
    required this.content,
    required this.origin,
    required this.fetchedAt,
    this.payload,
  });

  final Content content;
  final ContentOrigin origin;
  final DateTime fetchedAt;
  final String? payload;
}

abstract class ContentCache {
  Future<ContentSnapshot?> read();

  Future<void> write(ContentSnapshot snapshot);
}

/// Caché persistente del JSON de contenido.
class PrefsContentCache implements ContentCache {
  static const payloadKey = 'runa.content.payload';
  static const stampKey = 'runa.content.stamp';

  @override
  Future<ContentSnapshot?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = prefs.getString(payloadKey);
      if (payload == null) return null;
      final content = Content.decode(payload);
      if (content == null) return null;
      final stamp = prefs.getInt(stampKey);
      return ContentSnapshot(
        content: content,
        origin: ContentOrigin.cache,
        fetchedAt: stamp == null
            ? DateTime.fromMillisecondsSinceEpoch(0)
            : DateTime.fromMillisecondsSinceEpoch(stamp),
        payload: payload,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(ContentSnapshot snapshot) async {
    final payload = snapshot.payload;
    if (payload == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(payloadKey, payload);
      await prefs.setInt(stampKey, snapshot.fetchedAt.millisecondsSinceEpoch);
    } catch (_) {
      // Sin almacenamiento disponible: la app sigue funcionando en memoria.
    }
  }
}

/// Caché en memoria, útil para pruebas.
class MemoryContentCache implements ContentCache {
  ContentSnapshot? _snapshot;

  @override
  Future<ContentSnapshot?> read() async {
    final snapshot = _snapshot;
    if (snapshot == null) return null;
    // Igual que [PrefsContentCache]: lo leído de caché siempre es `cache`.
    return ContentSnapshot(
      content: snapshot.content,
      origin: ContentOrigin.cache,
      fetchedAt: snapshot.fetchedAt,
      payload: snapshot.payload,
    );
  }

  @override
  Future<void> write(ContentSnapshot snapshot) async {
    _snapshot = snapshot;
  }
}

class ContentRepository {
  ContentRepository({
    http.Client? client,
    AssetBundle? bundle,
    ContentCache? cache,
    String? remoteUrl,
  })  : _client = client ?? http.Client(),
        _bundle = bundle ?? rootBundle,
        _cache = cache ?? PrefsContentCache(),
        remoteUrl = remoteUrl ?? defaultRemoteUrl;

  static const assetPath = 'as/runa_fire.json';

  /// URL opcional para contenido remoto:
  /// `flutter run --dart-define=RUNA_CONTENT_URL=https://.../runa_fire.json`
  static const defaultRemoteUrl =
      String.fromEnvironment('RUNA_CONTENT_URL', defaultValue: '');

  final String remoteUrl;

  bool get hasRemote => remoteUrl.trim().isNotEmpty;

  final http.Client _client;
  final AssetBundle _bundle;
  final ContentCache _cache;

  Future<ContentSnapshot?> readCache() => _cache.read();

  /// Intenta remoto (si está configurado) y cae a la caché o al JSON incluido.
  ///
  /// Si la descarga falla, se conserva el último contenido guardado para que la
  /// app siga funcionando sin conexión.
  Future<ContentSnapshot> refresh() async {
    if (hasRemote) {
      final remote = await _fetchRemote();
      if (remote != null) return remote;
      final cached = await _cache.read();
      if (cached != null && !cached.content.isEmpty) return cached;
    }
    return _loadBundled();
  }

  Future<ContentSnapshot?> _fetchRemote() async {
    try {
      final response = await _client
          .get(Uri.parse(remoteUrl), headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final payload = utf8.decode(response.bodyBytes);
      final content = Content.decode(payload);
      if (content == null || content.isEmpty) return null;
      final snapshot = ContentSnapshot(
        content: content,
        origin: ContentOrigin.remote,
        fetchedAt: DateTime.now(),
        payload: payload,
      );
      await _cache.write(snapshot);
      return snapshot;
    } catch (_) {
      return null;
    }
  }

  Future<ContentSnapshot> _loadBundled() async {
    // Sin caché del bundle: el contenido ya se guarda en el dispositivo.
    final payload = await _bundle.loadString(assetPath, cache: false);
    final content = Content.fromPayloadOrEmpty(payload);
    final snapshot = ContentSnapshot(
      content: content,
      origin: ContentOrigin.bundled,
      fetchedAt: DateTime.now(),
      payload: payload,
    );
    await _cache.write(snapshot);
    return snapshot;
  }

  void dispose() => _client.close();
}
