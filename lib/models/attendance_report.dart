enum AttendanceReportGroup {
  overall,
  student,
  lecture,
  section,
  subject,
  instructor,
}

class AttendanceReportFilter {
  const AttendanceReportFilter({
    this.fromDate,
    this.toDate,
    this.studentId,
    this.instructorId,
    this.subjectId,
    this.sectionId,
    this.lectureId,
    this.status,
  });

  final String? fromDate;
  final String? toDate;
  final int? studentId;
  final int? instructorId;
  final int? subjectId;
  final int? sectionId;
  final int? lectureId;
  final String? status;
}

class AttendanceReportRow {
  const AttendanceReportRow({
    required this.id,
    required this.label,
    required this.expectedSessions,
    required this.totalRecords,
    required this.present,
    required this.absent,
    required this.late,
    required this.excused,
  });

  final int id;
  final String label;

  /// Active enrollment × non-cancelled lecture pairs in this row's scope.
  final int expectedSessions;

  /// Matching attendance rows; unmarked expected sessions are not records.
  final int totalRecords;
  final int present;
  final int absent;
  final int late;
  final int excused;

  /// Present + late divided by expected sessions.
  double get attendancePercentage =>
      expectedSessions == 0 ? 0 : (present + late) * 100 / expectedSessions;

  /// Absent divided by expected sessions.
  double get absencePercentage =>
      expectedSessions == 0 ? 0 : absent * 100 / expectedSessions;

  factory AttendanceReportRow.fromMap(Map<String, Object?> map) =>
      AttendanceReportRow(
        id: map['group_id'] as int,
        label: map['group_label'] as String,
        expectedSessions: map['expected_sessions'] as int? ?? 0,
        totalRecords: map['total_records'] as int? ?? 0,
        present: map['present_count'] as int? ?? 0,
        absent: map['absent_count'] as int? ?? 0,
        late: map['late_count'] as int? ?? 0,
        excused: map['excused_count'] as int? ?? 0,
      );
}

class AttendanceReport {
  const AttendanceReport({required this.group, required this.rows});

  final AttendanceReportGroup group;
  final List<AttendanceReportRow> rows;

  int get totalExpectedSessions =>
      rows.fold(0, (sum, row) => sum + row.expectedSessions);
  int get totalRecords => rows.fold(0, (sum, row) => sum + row.totalRecords);
  int get present => rows.fold(0, (sum, row) => sum + row.present);
  int get absent => rows.fold(0, (sum, row) => sum + row.absent);
  int get late => rows.fold(0, (sum, row) => sum + row.late);
  int get excused => rows.fold(0, (sum, row) => sum + row.excused);

  double get attendancePercentage => totalExpectedSessions == 0
      ? 0
      : (present + late) * 100 / totalExpectedSessions;
  double get absencePercentage =>
      totalExpectedSessions == 0 ? 0 : absent * 100 / totalExpectedSessions;
}

class ReportOption {
  const ReportOption({required this.id, required this.label});
  final int id;
  final String label;
}

class AttendanceReportOptions {
  const AttendanceReportOptions({
    required this.students,
    required this.instructors,
    required this.subjects,
    required this.sections,
    required this.lectures,
  });

  final List<ReportOption> students;
  final List<ReportOption> instructors;
  final List<ReportOption> subjects;
  final List<ReportOption> sections;
  final List<ReportOption> lectures;
}
