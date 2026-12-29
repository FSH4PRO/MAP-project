import 'attendance_report.dart';
import 'lecture.dart';

class AttendanceSummary {
  const AttendanceSummary({
    required this.totalRecords,
    required this.present,
    required this.absent,
    required this.late,
    required this.excused,
    required this.expectedSessions,
    required this.attendancePercentage,
  });

  final int totalRecords;
  final int present;
  final int absent;
  final int late;
  final int excused;
  final int expectedSessions;
  final double attendancePercentage;

  factory AttendanceSummary.fromReport(
    AttendanceReport report, {
    int? totalRecords,
  }) =>
      AttendanceSummary(
        totalRecords: totalRecords ?? report.totalRecords,
        present: report.present,
        absent: report.absent,
        late: report.late,
        excused: report.excused,
        expectedSessions: report.totalExpectedSessions,
        attendancePercentage: report.attendancePercentage,
      );
}

class RecentAttendanceActivity {
  const RecentAttendanceActivity({
    required this.studentName,
    required this.studentNumber,
    required this.subjectName,
    required this.sectionNumber,
    required this.lectureDate,
    required this.status,
    required this.recordedAt,
  });

  final String studentName;
  final String studentNumber;
  final String subjectName;
  final String sectionNumber;
  final String lectureDate;
  final String status;
  final String recordedAt;

  factory RecentAttendanceActivity.fromMap(Map<String, Object?> map) =>
      RecentAttendanceActivity(
        studentName: map['student_name'] as String,
        studentNumber: map['student_number'] as String,
        subjectName: map['subject_name'] as String,
        sectionNumber: map['section_number'] as String,
        lectureDate: map['lecture_date'] as String,
        status: map['attendance_status'] as String,
        recordedAt: map['recorded_at'] as String,
      );
}

class AttendanceTrendPoint {
  const AttendanceTrendPoint({
    required this.month,
    required this.expectedSessions,
    required this.attendedSessions,
  });

  final String month;
  final int expectedSessions;
  final int attendedSessions;

  double get percentage =>
      expectedSessions == 0 ? 0 : attendedSessions * 100 / expectedSessions;

  factory AttendanceTrendPoint.fromMap(Map<String, Object?> map) =>
      AttendanceTrendPoint(
        month: map['month'] as String,
        expectedSessions: map['expected_sessions'] as int? ?? 0,
        attendedSessions: map['attended_sessions'] as int? ?? 0,
      );
}

class DashboardSnapshot {
  const DashboardSnapshot({
    this.totalStudents,
    this.totalInstructors,
    this.totalSubjects,
    this.totalSections,
    this.totalLectures,
    this.totalEnrollments,
    this.attendance,
    this.recentLectures = const [],
    this.recentAttendance = const [],
    this.trends = const [],
  });

  final int? totalStudents;
  final int? totalInstructors;
  final int? totalSubjects;
  final int? totalSections;
  final int? totalLectures;
  final int? totalEnrollments;
  final AttendanceSummary? attendance;
  final List<Lecture> recentLectures;
  final List<RecentAttendanceActivity> recentAttendance;
  final List<AttendanceTrendPoint> trends;
}
