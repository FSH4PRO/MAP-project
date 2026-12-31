import 'package:final_project/utils/arabic_locale_data.dart';
import 'package:final_project/utils/date_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  setUpAll(initializeArabicDateFormatting);

  test('formats Arabic dates and month names', () {
    final date = DateTime(2026, 12, 27);
    final month = DateTime(2026, 12);

    expect(
      formatArabicDate('2026-12-27'),
      DateFormat.yMMMMd('ar').format(date),
    );
    expect(formatArabicMonth('2026-12'), DateFormat.yMMMM('ar').format(month));
    expect(formatArabicDate('2026-12-27'), isNot('2026-12-27'));
    expect(formatArabicMonth('2026-12'), isNot('2026-12'));
  });

  test('formats Arabic date and time', () {
    const timestamp = '2026-12-27T14:35:00';
    final expected = DateFormat.yMMMd(
      'ar',
    ).add_Hm().format(DateTime.parse(timestamp));

    expect(formatArabicDateTime(timestamp), expected);
    expect(formatArabicDateTime(timestamp), isNot(timestamp));
  });

  test('formats numbers using Arabic locale conventions', () {
    final expected = NumberFormat.decimalPattern('ar').format(12345);

    expect(formatArabicNumber(12345), expected);
    expect(formatArabicNumber(12345), isNot('12345'));
  });
}
