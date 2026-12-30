import 'package:final_project/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('academicYear', () {
    test('rejects academic years before 2025-2026', () {
      expect(academicYear('2024-2025'), isNotNull);
      expect(academicYear('2023-2024'), isNotNull);
    });

    test('accepts 2025-2026 and later consecutive years', () {
      expect(academicYear('2025-2026'), isNull);
      expect(academicYear('2026-2027'), isNull);
    });
  });
}
