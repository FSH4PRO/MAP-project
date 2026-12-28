import 'package:sqflite/sqflite.dart';

import '../models/attendance_report.dart';
import 'attendance_eligibility.dart';
import 'database_helper.dart';

/// SQL aggregation and filter-option queries for attendance reports.
class ReportDao {
  ReportDao(this._helper);
  final DatabaseHelper _helper;

  Future<Database> get _db => _helper.database;

  Future<List<AttendanceReportRow>> findRows(
    AttendanceReportFilter filter,
    AttendanceReportGroup group, {
    int? scopedInstructorId,
  }) async {
    final isStudentReport = group == AttendanceReportGroup.student;
    final clauses = <String>[eligibleLecturePredicate];
    final args = <Object?>[];
    void add(String clause, Object? value) {
      clauses.add(clause);
      args.add(value);
    }

    if (filter.fromDate != null) add('l.lecture_date >= ?', filter.fromDate);
    if (filter.toDate != null) add('l.lecture_date <= ?', filter.toDate);
    if (filter.instructorId != null) {
      add('sec.instructor_id = ?', filter.instructorId);
    }
    if (scopedInstructorId != null) {
      add('sec.instructor_id = ?', scopedInstructorId);
    }
    if (filter.subjectId != null) add('sec.subject_id = ?', filter.subjectId);
    if (filter.sectionId != null) add('l.section_id = ?', filter.sectionId);
    if (filter.lectureId != null) add('l.id = ?', filter.lectureId);
    final enrollmentWhere = filter.studentId == null
        ? ''
        : 'AND e.student_id = ?';
    if (filter.studentId != null) args.add(filter.studentId);

    final (String groupId, String groupLabel, String groupBy) = switch (group) {
      AttendanceReportGroup.overall => ('1', "'Overall attendance'", '1'),
      AttendanceReportGroup.student => (
        'ex.student_id',
        'ex.student_name',
        'ex.student_id, ex.student_name',
      ),
      AttendanceReportGroup.lecture => (
        'ex.lecture_id',
        'ex.lecture_label',
        'ex.lecture_id, ex.lecture_label',
      ),
      AttendanceReportGroup.section => (
        'ex.section_id',
        'ex.section_label',
        'ex.section_id, ex.section_label',
      ),
      AttendanceReportGroup.subject => (
        'ex.subject_id',
        'ex.subject_label',
        'ex.subject_id, ex.subject_label',
      ),
      AttendanceReportGroup.instructor => (
        'ex.instructor_id',
        'ex.instructor_name',
        'ex.instructor_id, ex.instructor_name',
      ),
    };
    final absentStatusColumn = isStudentReport
        ? 'rate_attendance.attendance_status'
        : 'a.attendance_status';
    final orderBy = isStudentReport
        ? 'absent_count DESC, group_label COLLATE NOCASE ASC, group_id ASC'
        : 'group_label COLLATE NOCASE';

    final db = await _db;
    final rows = await db.rawQuery(
      '''
      WITH lecture_scope AS (
        SELECT l.id AS lecture_id, l.lecture_date, l.start_time,
               l.section_id, sec.subject_id, sec.instructor_id,
               stmp.subject_code || ' · ' || stmp.subject_name AS subject_label,
               stmp.subject_name AS subject_name,
               'Section ' || sec.section_number || ' · ' || stmp.subject_name AS section_label,
               u.full_name AS instructor_name,
               l.lecture_date || ' · ' || stmp.subject_name || ' · ' || sec.section_number AS lecture_label
        FROM lectures l
        JOIN sections sec ON sec.id = l.section_id
        JOIN subjects stmp ON stmp.id = sec.subject_id
        JOIN instructors i ON i.id = sec.instructor_id
        JOIN users u ON u.id = i.user_id
        WHERE ${clauses.join(' AND ')}
      ), expected AS (
        SELECT ls.*, e.student_id, st.full_name AS student_name
        FROM lecture_scope ls
        JOIN enrollments e ON e.section_id = ls.section_id AND e.status = 'active'
        JOIN students st ON st.id = e.student_id
        WHERE $eligibleStudentPredicate $enrollmentWhere
      )
      SELECT $groupId AS group_id, $groupLabel AS group_label,
             COUNT(*) AS expected_sessions,
             COUNT(a.id) AS total_records,
             COALESCE(SUM(CASE WHEN a.attendance_status = 'present' THEN 1 ELSE 0 END), 0) AS present_count,
             COALESCE(SUM(CASE WHEN $absentStatusColumn = 'absent' THEN 1 ELSE 0 END), 0) AS absent_count,
             COALESCE(SUM(CASE WHEN a.attendance_status = 'late' THEN 1 ELSE 0 END), 0) AS late_count,
             COALESCE(SUM(CASE WHEN a.attendance_status = 'excused' THEN 1 ELSE 0 END), 0) AS excused_count,
             COALESCE(SUM(CASE
               WHEN rate_attendance.attendance_status IN ('present', 'late') THEN 1
               ELSE 0
             END), 0) AS attended_sessions,
             COALESCE(SUM(CASE
               WHEN rate_attendance.attendance_status = 'absent' THEN 1
               ELSE 0
             END), 0) AS absence_sessions
      FROM expected ex
      LEFT JOIN attendance a ON a.lecture_id = ex.lecture_id
        AND a.student_id = ex.student_id
        ${filter.status == null ? '' : 'AND a.attendance_status = ?'}
      LEFT JOIN attendance rate_attendance ON rate_attendance.lecture_id = ex.lecture_id
        AND rate_attendance.student_id = ex.student_id
      GROUP BY $groupBy
      ORDER BY $orderBy
      ''',
      [...args, if (filter.status != null) filter.status],
    );
    return rows.map(AttendanceReportRow.fromMap).toList();
  }

  Future<AttendanceReportOptions> findOptions({int? instructorId}) async {
    final db = await _db;
    final scope = instructorId == null ? '' : 'AND sec.instructor_id = ?';
    final args = instructorId == null ? const <Object?>[] : [instructorId];

    Future<List<ReportOption>> query(
      String sql, [
      List<Object?> values = const [],
    ]) async {
      final rows = await db.rawQuery(sql, values);
      return rows
          .map(
            (row) => ReportOption(
              id: row['id'] as int,
              label: row['label'] as String,
            ),
          )
          .toList();
    }

    final students = await query('''
      SELECT DISTINCT st.id, st.full_name || ' · ' || st.student_number AS label
      FROM students st
      WHERE ${instructorId == null ? '1 = 1' : '''EXISTS (
        SELECT 1 FROM enrollments e JOIN sections sec ON sec.id = e.section_id
        WHERE e.student_id = st.id AND e.status = 'active' AND sec.instructor_id = ?
      )'''}
      ORDER BY st.full_name COLLATE NOCASE
      ''', args);
    final instructors = await query('''
      SELECT DISTINCT i.id, u.full_name AS label
      FROM instructors i JOIN users u ON u.id = i.user_id
      JOIN sections sec ON sec.instructor_id = i.id
      WHERE 1 = 1 $scope ORDER BY u.full_name COLLATE NOCASE
      ''', args);
    final subjects = await query('''
      SELECT DISTINCT sub.id, sub.subject_code || ' · ' || sub.subject_name AS label
      FROM subjects sub JOIN sections sec ON sec.subject_id = sub.id
      WHERE 1 = 1 $scope ORDER BY sub.subject_name COLLATE NOCASE
      ''', args);
    final sections = await query('''
      SELECT DISTINCT sec.id, sub.subject_name || ' · Section ' || sec.section_number AS label
      FROM sections sec JOIN subjects sub ON sub.id = sec.subject_id
      WHERE 1 = 1 $scope ORDER BY sub.subject_name COLLATE NOCASE, sec.section_number
      ''', args);
    final lectures = await query('''
      SELECT l.id, l.lecture_date || ' · ' || sub.subject_name || ' · ' || sec.section_number AS label
      FROM lectures l JOIN sections sec ON sec.id = l.section_id
      JOIN subjects sub ON sub.id = sec.subject_id
      WHERE l.status <> 'cancelled' $scope
      ORDER BY l.lecture_date DESC, l.start_time DESC
      ''', args);

    return AttendanceReportOptions(
      students: students,
      instructors: instructors,
      subjects: subjects,
      sections: sections,
      lectures: lectures,
    );
  }
}
