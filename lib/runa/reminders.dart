import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// Identificador estable (FNV-1a) para que el mismo evento conserve su id de
/// notificación entre ejecuciones y se pueda cancelar correctamente.
int stableNotificationId(String value) {
  var hash = 0x811c9dc5;
  for (final unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}

/// Calcula cuándo avisar: 09:00 del día anterior o, si ya pasó, una hora antes.
DateTime? reminderTimeFor(EventItem event, {DateTime? now}) {
  final start = event.startsAt;
  if (start == null) return null;
  final current = now ?? DateTime.now();

  final dayBefore = DateTime(start.year, start.month, start.day, 9)
      .subtract(const Duration(days: 1));
  if (dayBefore.isAfter(current)) return dayBefore;

  final hourBefore = start.subtract(const Duration(hours: 1));
  if (hourBefore.isAfter(current)) return hourBefore;

  return null;
}

class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const channelId = 'runa_eventos';
  static const channelName = 'Recordatorios de eventos';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  bool get supported => !kIsWeb;
  bool get initialized => _initialized;

  Future<bool> ensureInitialized() async {
    if (_initialized) return true;
    if (!supported) return false;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(_deviceLocation());

      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: darwin,
        macOS: darwin,
        linux: LinuxInitializationSettings(defaultActionName: 'Abrir'),
      );

      final result = await _plugin.initialize(settings);
      _initialized = result ?? false;
    } catch (_) {
      _initialized = false;
    }
    return _initialized;
  }

  Future<bool> requestPermission() async {
    if (!await ensureInitialized()) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await android?.requestNotificationsPermission();
        return granted ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macos = _plugin.resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin>();
        final granted = await macos?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> scheduleFor(EventItem event) async {
    final when = reminderTimeFor(event);
    if (when == null) return false;
    if (!await requestPermission()) return false;

    try {
      await _plugin.zonedSchedule(
        stableNotificationId(event.id),
        'Runa Fire · ${event.name}',
        _bodyFor(event),
        tz.TZDateTime.from(when, tz.local),
        _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: event.id,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelFor(EventItem event) async {
    try {
      await _plugin.cancel(stableNotificationId(event.id));
    } catch (_) {
      // Si el plugin no está disponible no hay nada que cancelar.
    }
  }

  String _bodyFor(EventItem event) {
    final place = event.place.isEmpty ? '' : ' · ${event.place}';
    final start = event.startsAt;
    final when = reminderTimeFor(event);
    if (start != null && when != null && start.difference(when).inHours >= 12) {
      return 'Mañana nos vemos en ${event.name}$place';
    }
    return '${event.name} comienza en aproximadamente una hora$place';
  }

  NotificationDetails _details() => const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription:
              'Avisos antes de cada encuentro de la comunidad Runa Fire.',
          importance: Importance.high,
          priority: Priority.high,
          color: Color(0xffffa726),
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        linux: LinuxNotificationDetails(),
      );

  /// Zona horaria local aproximada a partir del desfase actual del sistema.
  /// La base de datos de `timezone` no expone el nombre del dispositivo sin
  /// otro plugin, así que se usa `Etc/GMT±N` (válido para desfases enteros).
  tz.Location _deviceLocation() {
    final offset = DateTime.now().timeZoneOffset;
    if (offset == Duration.zero) return tz.UTC;
    if (offset.inMinutes % 60 != 0) return tz.UTC;
    final hours = offset.inMinutes ~/ 60;
    final name = 'Etc/GMT${hours >= 0 ? '-' : '+'}${hours.abs()}';
    try {
      return tz.getLocation(name);
    } catch (_) {
      return tz.UTC;
    }
  }
}
