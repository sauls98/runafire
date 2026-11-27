import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dates.dart';
import '../models.dart';
import '../runa_api.dart';

Future<bool> _open(Uri uri) async {
  try {
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  } catch (_) {
    // Se informa al llamador para que muestre un aviso.
  }
  return false;
}

/// Abre un enlace (https) en el navegador del teléfono.
Future<bool> openExternalLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Abre la descarga de una foto de la galería en el navegador / gestor de descargas del teléfono.
Future<bool> openPhotoDownload(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Abre una página del portal web (reglamento, términos…) en el navegador.
Future<bool> openPortalPage(String path) {
  final base = RunaApiConfig.baseUrl.replaceFirst(RegExp(r'/api/app/v1/?$'), '');
  return openPhotoDownload('$base$path');
}

String _gcalDate(DateTime date) {
  final utc = date.toUtc();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}${two(utc.month)}${two(utc.day)}'
      'T${two(utc.hour)}${two(utc.minute)}00Z';
}

Uri calendarUriFor(EventItem event) {
  final start = event.startsAt ?? DateTime.now();
  final end = start.add(const Duration(hours: 2));
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': event.name,
    'dates': '${_gcalDate(start)}/${_gcalDate(end)}',
    if (event.place.isNotEmpty) 'location': event.place,
    if (event.description.isNotEmpty) 'details': event.description,
  });
}

Uri mapsUriFor(String place) => Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': place,
    });

Future<bool> openCalendar(EventItem event) => _open(calendarUriFor(event));

Future<bool> openMap(String place) => _open(mapsUriFor(place));

Future<void> copyEventDetails(EventItem event) {
  final lines = <String>[
    event.name,
    if (event.date != null) formatWeekdayDate(event.date!),
    if (event.timeLabelOrEmpty.isNotEmpty) 'Hora: ${event.timeLabelOrEmpty}',
    if (event.place.isNotEmpty) event.place,
    if (event.sessions.isNotEmpty) '',
    if (event.sessions.isNotEmpty) 'Programa:',
    for (final session in event.sessions)
      '· ${[session.timeLabel, session.activity].where((part) => part.isNotEmpty).join(' — ')}',
    if (event.description.isNotEmpty) '',
    if (event.description.isNotEmpty) event.description,
  ];

  return Clipboard.setData(ClipboardData(text: lines.join('\n')));
}
