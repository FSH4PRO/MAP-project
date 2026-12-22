/// Date and time helpers shared by lectures, filters and reports.
///
/// Dates are stored as `yyyy-MM-dd` and times as `HH:mm` (zero padded), so
/// they stay sortable and comparable as plain strings inside SQLite.
class DateHelpers {
  DateHelpers._();

  /// First day of the week used by the "this week" filter (Saturday).
  /// Change it to [DateTime.sunday] if the university week starts on Sunday.
  static const int weekStartDay = DateTime.saturday;

  // Index = DateTime.weekday - 1 (Monday = 1 ... Sunday = 7).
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

  /// `2026-03-07`
  static String formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';

  /// `09:05`
  static String formatTime(int hour, int minute) =>
      '${_two(hour)}:${_two(minute)}';

  /// Today's date as `yyyy-MM-dd`.
  static String today() => formatDate(DateTime.now());

  /// Strict parser for `yyyy-MM-dd`. Returns null for anything else,
  /// including impossible dates such as `2026-02-31`.
  static DateTime? parseDate(String? raw) {
    final text = raw?.trim() ?? '';
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return null;
    final parsed = DateTime.tryParse(text);
    if (parsed == null || formatDate(parsed) != text) return null;
    return parsed;
  }

  /// Arabic weekday name of [date].
  static String weekdayName(DateTime date) => _weekdayNames[date.weekday - 1];

  /// First and last day (inclusive) of the week that contains [reference].
  static ({String from, String to}) weekRange([DateTime? reference]) {
    final base = reference ?? DateTime.now();
    final day = DateTime(base.year, base.month, base.day);
    final offset = (day.weekday - weekStartDay + 7) % 7;
    final start = DateTime(day.year, day.month, day.day - offset);
    final end = DateTime(start.year, start.month, start.day + 6);
    return (from: formatDate(start), to: formatDate(end));
  }
}
