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
    '${formatArabicNumber(value, fractionDigits: fractionDigits)}٪';
