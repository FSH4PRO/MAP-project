const Object _notProvided = Object();

class Attendance {
  const Attendance({
    this.id,
    required this.lectureId,
    required this.studentId,
    required this.attendanceStatus,
    this.notes,
    this.recordedBy,
    this.recordedAt,
  });

  final int? id;
  final int lectureId;
  final int studentId;
  final String attendanceStatus;
  final String? notes;
  final int? recordedBy;
  final String? recordedAt;

  factory Attendance.fromMap(Map<String, dynamic> map) => Attendance(
    id: map['id'] as int?,
    lectureId: map['lecture_id'] as int,
    studentId: map['student_id'] as int,
    attendanceStatus: map['attendance_status'] as String,
    notes: map['notes'] as String?,
    recordedBy: map['recorded_by'] as int?,
    recordedAt: map['recorded_at'] as String?,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'lecture_id': lectureId,
    'student_id': studentId,
    'attendance_status': attendanceStatus,
    'notes': notes,
    'recorded_by': recordedBy,
    if (recordedAt != null) 'recorded_at': recordedAt,
  };

  Attendance copyWith({
    Object? id = _notProvided,
    int? lectureId,
    int? studentId,
    String? attendanceStatus,
    Object? notes = _notProvided,
    Object? recordedBy = _notProvided,
    Object? recordedAt = _notProvided,
  }) => Attendance(
    id: identical(id, _notProvided) ? this.id : id as int?,
    lectureId: lectureId ?? this.lectureId,
    studentId: studentId ?? this.studentId,
    attendanceStatus: attendanceStatus ?? this.attendanceStatus,
    notes: identical(notes, _notProvided) ? this.notes : notes as String?,
    recordedBy: identical(recordedBy, _notProvided)
        ? this.recordedBy
        : recordedBy as int?,
    recordedAt: identical(recordedAt, _notProvided)
        ? this.recordedAt
        : recordedAt as String?,
  );
}

/// Optional criteria shared by attendance history and reporting queries.
class AttendanceFilter {
  const AttendanceFilter({
    this.lectureId,
    this.studentId,
    this.subjectId,
    this.sectionId,
    this.status,
    this.fromDate,
    this.toDate,
  });

  final int? lectureId;
  final int? studentId;
  final int? subjectId;
  final int? sectionId;
  final String? status;

  /// Inclusive ISO-8601 calendar dates (`yyyy-MM-dd`).
  final String? fromDate;

  /// Inclusive ISO-8601 calendar dates (`yyyy-MM-dd`).
  final String? toDate;
}

class AttendanceStatistics {
  const AttendanceStatistics({
    required this.total,
    required this.expectedSessions,
    required this.present,
    required this.absent,
    required this.late,
    required this.excused,
    required this.attendedSessions,
  });

  final int total;
  final int expectedSessions;
  final int present;
  final int absent;
  final int late;
  final int excused;
  final int attendedSessions;

  double get attendanceRate => expectedSessions == 0
      ? 0
      : attendedSessions / expectedSessions;

  factory AttendanceStatistics.fromMap(Map<String, Object?> map) =>
      AttendanceStatistics(
        total: map['total'] as int? ?? 0,
        expectedSessions: map['expected_sessions'] as int? ?? 0,
        present: map['present'] as int? ?? 0,
        absent: map['absent'] as int? ?? 0,
        late: map['late'] as int? ?? 0,
        excused: map['excused'] as int? ?? 0,
        attendedSessions: map['attended_sessions'] as int? ?? 0,
      );
}
