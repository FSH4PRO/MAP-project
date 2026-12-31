import 'package:final_project/utils/validators.dart' as validators;
import 'package:final_project/utils/arabic_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('numeric input normalization converts Arabic and Persian digits', () {
    expect(normalizeNumericInput('٢٠٢٦'), '2026');
    expect(normalizeNumericInput('۱۲۳۴'), '1234');
    expect(normalizeSearchText('محمد ١٢٣'), normalizeSearchText('محمد 123'));
  });
  group('student and subject validators', () {
    test('studentNumber accepts trimmed letters and digits only', () {
      expect(validators.studentNumber(' S123 '), isNull);
      expect(validators.studentNumber('S١٢٣'), isNull);
      expect(validators.studentNumber('S-123'), isNotNull);
      expect(validators.studentNumber(''), isNotNull);
    });

    test('phone accepts 7 to 15 digits with an optional leading plus', () {
      expect(validators.phone('+963 900 000 000'), isNull);
      expect(validators.phone('٠٩٩١٢٣٤٥٦٧'), isNull);
      expect(validators.phone('۰۹۹۱۲۳۴۵۶۷'), isNull);
      expect(validators.phone('12+345678'), isNotNull);
      expect(validators.phone('123456'), isNotNull);
      expect(validators.phone('1234567890123456'), isNotNull);
    });

    test('yearRange requires exactly four digits', () {
      expect(validators.yearRange('2026'), isNull);
      expect(validators.yearRange('٢٠٢٦'), isNull);
      expect(validators.yearRange('۲۰۲۶'), isNull);
      expect(validators.yearRange('026'), isNotNull);
      expect(validators.yearRange('02026'), isNotNull);
      expect(validators.yearRange('abcd'), isNotNull);
    });

    test('subjectCode accepts letters, digits, and underscore', () {
      expect(validators.subjectCode('CS101'), isNull);
      expect(validators.subjectCode('CS١٠١'), isNull);
      expect(validators.subjectCode('CS 101'), isNotNull);
    });

    test('positiveInt rejects zero and negative values', () {
      expect(validators.positiveInt(3), isNull);
      expect(validators.positiveInt('٣'), isNull);
      expect(validators.positiveInt('۳'), isNull);
      expect(validators.positiveInt(0), isNotNull);
      expect(validators.positiveInt(-2), isNotNull);
    });
  });

  group('academicYear', () {
    test('rejects academic years before 2025-2026', () {
      expect(validators.academicYear('2024-2025'), isNotNull);
      expect(validators.academicYear('2023-2024'), isNotNull);
    });

    test('accepts 2025-2026 and later consecutive years', () {
      expect(validators.academicYear('2025-2026'), isNull);
      expect(validators.academicYear('٢٠٢٥-٢٠٢٦'), isNull);
      expect(validators.academicYear('۲۰۲۵-۲۰۲۶'), isNull);
      expect(validators.academicYear('2026-2027'), isNull);
    });
  });
}
