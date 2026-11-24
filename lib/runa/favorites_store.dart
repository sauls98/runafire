import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Favoritos persistentes de eventos y fotos.
class FavoritesStore extends ChangeNotifier {
  FavoritesStore({SharedPreferences? preferences}) : _prefs = preferences;

  static const eventsKey = 'runa.favorites.events';
  static const photosKey = 'runa.favorites.photos';

  SharedPreferences? _prefs;
  final Set<String> _events = <String>{};
  final Set<String> _photos = <String>{};
  bool _loaded = false;

  bool get loaded => _loaded;
  int get eventCount => _events.length;
  int get photoCount => _photos.length;
  int get count => _events.length + _photos.length;
  Set<String> get eventIds => Set.unmodifiable(_events);
  Set<String> get photoIds => Set.unmodifiable(_photos);

  bool isEventFavorite(String id) => _events.contains(id);

  bool isPhotoFavorite(String id) => _photos.contains(id);

  Future<void> load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      _events
        ..clear()
        ..addAll(_prefs?.getStringList(eventsKey) ?? const <String>[]);
      _photos
        ..clear()
        ..addAll(_prefs?.getStringList(photosKey) ?? const <String>[]);
    } catch (_) {
      // Sin almacenamiento: se mantiene en memoria durante la sesión.
    }
    _loaded = true;
    notifyListeners();
  }

  Future<bool> toggleEvent(String id) async {
    final active = !_events.remove(id);
    if (active) _events.add(id);
    notifyListeners();
    await _save();
    return active;
  }

  Future<bool> togglePhoto(String id) async {
    final active = !_photos.remove(id);
    if (active) _photos.add(id);
    notifyListeners();
    await _save();
    return active;
  }

  Future<void> _save() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setStringList(eventsKey, _events.toList()..sort());
      await _prefs?.setStringList(photosKey, _photos.toList()..sort());
    } catch (_) {
      // Se conserva el estado en memoria aunque falle el guardado.
    }
  }
}
