import 'package:final_project/services/attendance_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('present and late count as attended', () {
    expect(
      AttendanceCalculator.attendancePercentage(present: 2, late: 1, absent: 1),
      closeTo(75, 0.001),
    );
  });

  test('excused is excluded from the considered denominator', () {
    expect(
      AttendanceCalculator.consideredCount(present: 2, late: 1, absent: 1),
      4,
    );
  });

  test('zero considered returns N/A', () {
    expect(
      AttendanceCalculator.attendancePercentage(present: 0, late: 0, absent: 0),
      isNull,
    );
    expect(
      AttendanceCalculator.formatPercentage(present: 0, late: 0, absent: 0),
      'N/A',
    );
  });
}
