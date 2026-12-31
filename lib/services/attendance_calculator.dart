/// Pure attendance percentage rules. Screens and providers must not duplicate
/// these formulas.
class AttendanceCalculator {
  const AttendanceCalculator._();

  static const bool lateCountsAsAttended = true;
  static const bool excusedIncludedInPercentage = false;

  static int attendedCount({required int present, required int late}) =>
      present + (lateCountsAsAttended ? late : 0);

  static int consideredCount({
    required int present,
    required int late,
    required int absent,
  }) => present + (lateCountsAsAttended ? late : 0) + absent;

  static double? attendancePercentage({
    required int present,
    required int late,
    required int absent,
  }) {
    final considered = consideredCount(
      present: present,
      late: late,
      absent: absent,
    );
    if (considered == 0) return null;
    return attendedCount(present: present, late: late) * 100 / considered;
  }

  static String formatPercentage({
    required int present,
    required int late,
    required int absent,
  }) {
    final percentage = attendancePercentage(
      present: present,
      late: late,
      absent: absent,
    );
    return percentage == null ? 'N/A' : '${percentage.toStringAsFixed(1)}%';
  }
}
