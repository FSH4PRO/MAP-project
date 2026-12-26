
import 'package:intl/intl.dart';

/// Formats persisted ISO dates for Arabic UI without changing database values.
String formatArabicDate(String isoDate) {
  final date = DateTime.tryParse(isoDate);
  if (date == null) return isoDate;
  return DateFormat.yMMMMd('ar').format(date);
}

/// Formats an ISO year-month label such as `2026-09` for the dashboard chart.
String formatArabicMonth(String isoMonth) {
  final date = DateTime.tryParse('$isoMonth-01');
  if (date == null) return isoMonth;
  return DateFormat.yMMMM('ar').format(date);
}

/// Formats SQLite's ISO timestamp for a user-facing Arabic date/time label.
String formatArabicDateTime(String timestamp) {
  final date = DateTime.tryParse(timestamp);
  if (date == null) return timestamp;
  return DateFormat.yMMMd('ar').add_Hm().format(date);
}

/// Formats counts and percentages with Arabic locale conventions.
String formatArabicNumber(num value, {int fractionDigits = 0}) {
  final format = NumberFormat.decimalPattern('ar')
    ..minimumFractionDigits = fractionDigits
    ..maximumFractionDigits = fractionDigits;
  return format.format(value);
}

String formatArabicPercent(num value, {int fractionDigits = 1}) =>
    '${formatArabicNumber(value, fractionDigits: fractionDigits)}%';

/// Date and time helpers shared by lectures, filters and reports.
class DateHelpers {
  DateHelpers._();

  /// First day of the week used by the "this week" filter (Saturday).
  static const int weekStartDay = DateTime.saturday;

  static const List<String> _weekdayNames = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// Returns date as yyyy-MM-dd.
  static String formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';

  /// Returns time as HH:mm.
  static String formatTime(int hour, int minute) =>
      '${_two(hour)}:${_two(minute)}';

  static String today() => formatDate(DateTime.now());

  /// Strict parser for yyyy-MM-dd.
  static DateTime? parseDate(String? raw) {
    final text = raw?.trim() ?? '';
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return null;
    final parsed = DateTime.tryParse(text);
    if (parsed == null || formatDate(parsed) != text) return null;
    return parsed;
  }

  static String weekdayName(DateTime date) =>
      _weekdayNames[date.weekday - 1];

  static ({String from, String to}) weekRange([DateTime? reference]) {
    final base = reference ?? DateTime.now();
    final day = DateTime(base.year, base.month, base.day);
    final offset = (day.weekday - weekStartDay + 7) % 7;
    final start = DateTime(day.year, day.month, day.day - offset);
    final end = DateTime(start.year, start.month, start.day + 6);
    return (from: formatDate(start), to: formatDate(end));
  }
}
