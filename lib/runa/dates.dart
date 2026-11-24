/// Utilidades de fecha en español sin dependencia de datos de locale.
///
/// Los datos de `as/runa_fire.json` pueden escribir las fechas de varias
/// formas; aquí se toleran las más habituales y, si no se puede interpretar,
/// se conserva el texto original para mostrarlo tal cual.
library;

const List<String> _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const List<String> _monthsShort = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

const List<String> _weekdays = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

DateTime? _safeDate(int year, int month, int day) {
  if (year < 1900 || year > 2200) return null;
  if (month < 1 || month > 12) return null;
  if (day < 1 || day > 31) return null;
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

int? _monthIndex(String word) {
  final clean = word
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u');
  for (var i = 0; i < _months.length; i++) {
    final month = _months[i];
    if (clean == month) return i + 1;
    if (clean.length >= 3 && month.startsWith(clean)) return i + 1;
  }
  if (clean.startsWith('set') || clean.startsWith('sept')) return 9;
  const english = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
  return english[clean.length >= 3 ? clean.substring(0, 3) : clean];
}

/// Interpreta fechas como `2026-12-12`, `12/12/2026`, `12-12-2026`,
/// `12 de diciembre de 2026`, `diciembre 12, 2026` o `12 dic 2026`.
DateTime? parseLooseDate(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(text);
  if (iso != null) {
    return _safeDate(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
  }

  final numeric = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})').firstMatch(text);
  if (numeric != null) {
    var year = int.parse(numeric.group(3)!);
    if (year < 100) year += 2000;
    return _safeDate(
      year,
      int.parse(numeric.group(2)!),
      int.parse(numeric.group(1)!),
    );
  }

  final normalized = text
      .toLowerCase()
      .replaceAll(',', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final dayFirst = RegExp(r'^(\d{1,2})\s*(?:de\s+)?([a-záéíóúü]+)\.?\s*(?:de\s+)?(\d{4})$')
      .firstMatch(normalized);
  if (dayFirst != null) {
    final month = _monthIndex(dayFirst.group(2)!);
    if (month != null) {
      return _safeDate(
        int.parse(dayFirst.group(3)!),
        month,
        int.parse(dayFirst.group(1)!),
      );
    }
  }

  final monthFirst =
      RegExp(r'^([a-záéíóúü]+)\.?\s*(\d{1,2})\s*(?:de\s+)?(\d{4})$').firstMatch(normalized);
  if (monthFirst != null) {
    final month = _monthIndex(monthFirst.group(1)!);
    if (month != null) {
      return _safeDate(
        int.parse(monthFirst.group(3)!),
        month,
        int.parse(monthFirst.group(2)!),
      );
    }
  }

  return null;
}

/// Interpreta horas como `15:00`, `15.30`, `15h`, `3:00 pm` o `9 a.m.`.
({int hour, int minute})? parseLooseTime(String raw) {
  final text = raw.trim().toLowerCase();
  if (text.isEmpty) return null;

  final match = RegExp(r'^(\d{1,2})(?:[:.h](\d{2}))?\s*(a\.?\s?m\.?|p\.?\s?m\.?)?')
      .firstMatch(text);
  if (match == null) return null;

  var hour = int.parse(match.group(1)!);
  final minute = int.tryParse(match.group(2) ?? '') ?? 0;
  final meridiem = match.group(3)?.replaceAll(RegExp(r'[.\s]'), '');

  if (meridiem == 'pm' && hour < 12) hour += 12;
  if (meridiem == 'am' && hour == 12) hour = 0;

  if (hour > 23 || minute > 59) return null;
  return (hour: hour, minute: minute);
}

String _two(int value) => value.toString().padLeft(2, '0');

String formatTime(int hour, int minute) => '${_two(hour)}:${_two(minute)}';

String formatTimeLabel(String raw) {
  final parsed = parseLooseTime(raw);
  if (parsed == null) return raw.trim();
  return formatTime(parsed.hour, parsed.minute);
}

String formatLongDate(DateTime date) =>
    '${date.day} de ${_months[date.month - 1]} de ${date.year}';

String formatWeekdayDate(DateTime date) =>
    '${_weekdays[date.weekday - 1]}, ${formatLongDate(date)}';

String formatMonthYear(DateTime date) {
  final month = _months[date.month - 1];
  return '${month[0].toUpperCase()}${month.substring(1)} ${date.year}';
}

String formatDayNumber(DateTime date) => _two(date.day);

String formatMonthShort(DateTime date) => _monthsShort[date.month - 1];

String formatWeekdayShort(DateTime date) => _weekdays[date.weekday - 1];

/// Texto corto y humano para la cuenta atrás.
String countdownLabel(DateTime target, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = target.difference(current);

  if (diff.isNegative) return 'Ya comenzó';

  if (diff.inMinutes < 60) return 'Falta menos de 1 hora';
  if (diff.inHours < 24) {
    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    if (minutes == 0) return 'Faltan $hours ${hours == 1 ? 'hora' : 'horas'}';
    return 'Faltan $hours h $minutes min';
  }

  final days = diff.inDays;
  if (days == 1) return 'Falta 1 día';
  if (days < 45) return 'Faltan $days días';

  final months = (days / 30).floor();
  return months <= 1 ? 'Falta ~1 mes' : 'Faltan ~$months meses';
}

/// Bloque compacto de dos líneas para el "chip" de fecha de cada tarjeta.
({String top, String bottom}) dateBadge(DateTime date) =>
    (top: formatDayNumber(date), bottom: formatMonthShort(date));
