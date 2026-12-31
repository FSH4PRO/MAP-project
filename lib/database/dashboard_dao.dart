import 'package:sqflite/sqflite.dart';

import '../models/dashboard.dart';
import '../models/lecture.dart';
import 'attendance_eligibility.dart';
import 'database_helper.dart';

/// Batched dashboard reads. No business or permission policy lives in this DAO.
class DashboardDao {
  DashboardDao(this._helper);
  final DatabaseHelper _helper;

  Future<Database> get _db => _helper.database;

  Future<Map<String, int>> countEntities({int? instructorId}) async {
    final db = await _db;
    final lectureScope = instructorId == null
        ? ''
        : 'WHERE sec.instructor_id = ?';
    final enrollmentScope = instructorId == null
        ? ''
        : 'JOIN sections sec ON sec.id = e.section_id WHERE sec.instructor_id = ?';
    final lectureArgs = instructorId == null
        ? const <Object?>[]
        : [instructorId];
    final enrollmentArgs = instructorId == null
        ? const <Object?>[]
        : [instructorId];
    final lectureRows = await db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM lectures l
      JOIN sections sec ON sec.id = l.section_id
      $lectureScope
      ''', lectureArgs);
    final enrollmentRows = await db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM enrollments e
      $enrollmentScope
      ''', enrollmentArgs);
    final rows = await db.rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM students) AS students,
        (SELECT COUNT(*) FROM instructors) AS instructors,
        (SELECT COUNT(*) FROM subjects) AS subjects,
        (SELECT COUNT(*) FROM sections) AS sections
      ''');
    final values = rows.single;
    var students = values['students'] as int? ?? 0;
    if (instructorId != null) {
      final own = await db.rawQuery(
        '''
        SELECT COUNT(DISTINCT e.student_id) AS total
        FROM enrollments e
        JOIN sections sec ON sec.id = e.section_id
        WHERE sec.instructor_id = ?
        ''',
        [instructorId],
      );
      students = own.single['total'] as int? ?? 0;
    }
    return {
      'students': students,
      'instructors': values['instructors'] as int? ?? 0,
      'subjects': values['subjects'] as int? ?? 0,
      'sections': values['sections'] as int? ?? 0,
      'lectures': lectureRows.single['total'] as int? ?? 0,
      'enrollments': enrollmentRows.single['total'] as int? ?? 0,
    };
  }

  /// Counts persisted attendance rows, without applying reporting eligibility.
  /// Instructor dashboards are limited to that instructor's sections.
  Future<int> countAttendanceRecords({int? instructorId}) async {
    final db = await _db;
    final scope = instructorId == null ? '' : 'AND sec.instructor_id = ?';
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM attendance a
      JOIN lectures l ON l.id = a.lecture_id
      JOIN sections sec ON sec.id = l.section_id
      WHERE 1 = 1 $scope
      ''',
      instructorId == null ? const [] : [instructorId],
    );
    return rows.single['total'] as int? ?? 0;
  }

  Future<List<Lecture>> findRecentLectures({
    int? instructorId,
    int limit = 5,
  }) async {
    final db = await _db;
    final where = instructorId == null ? '' : 'WHERE sec.instructor_id = ?';
    final rows = await db.rawQuery(
      '''
      SELECT l.id, l.section_id, l.lecture_date, l.start_time, l.end_time,
             l.topic, l.status, l.created_at,
             sub.subject_name, sec.section_number, sec.semester,
             sec.academic_year, u.full_name AS instructor_name
      FROM lectures l
      JOIN sections sec ON sec.id = l.section_id
      JOIN subjects sub ON sub.id = sec.subject_id
      JOIN instructors i ON i.id = sec.instructor_id
      JOIN users u ON u.id = i.user_id
      $where
      ORDER BY l.lecture_date DESC, l.start_time DESC, l.id DESC
      LIMIT ?
      ''',
      [?instructorId, limit],
    );
    return rows.map(Lecture.fromMap).toList();
  }

  Future<List<RecentAttendanceActivity>> findRecentAttendance({
    int? instructorId,
    int limit = 8,
  }) async {
    final db = await _db;
    final clauses = <String>["l.status <> 'cancelled'"];
    final args = <Object?>[];
    if (instructorId != null) {
      clauses.add('sec.instructor_id = ?');
      args.add(instructorId);
    }
    final rows = await db.rawQuery(
      '''
      SELECT st.full_name AS student_name, st.student_number,
             sub.subject_name, sec.section_number, l.lecture_date,
             a.attendance_status, a.recorded_at
      FROM attendance a
      JOIN students st ON st.id = a.student_id
      JOIN lectures l ON l.id = a.lecture_id
      JOIN sections sec ON sec.id = l.section_id
      JOIN subjects sub ON sub.id = sec.subject_id
      WHERE ${clauses.join(' AND ')}
      ORDER BY a.recorded_at DESC, a.id DESC
      LIMIT ?
      ''',
      [...args, limit],
    );
    return rows.map(RecentAttendanceActivity.fromMap).toList();
  }

  Future<List<AttendanceTrendPoint>> findAttendanceTrends({
    int? instructorId,
    int months = 6,
  }) async {
    final db = await _db;
    final instructorClause = instructorId == null
        ? ''
        : 'AND sec.instructor_id = ?';
    final rows = await db.rawQuery(
      '''
      SELECT substr(l.lecture_date, 1, 7) AS month,
             COUNT(*) AS expected_sessions,
             COALESCE(SUM(CASE
               WHEN a.attendance_status IN ('present', 'late') THEN 1 ELSE 0
             END), 0) AS attended_sessions
      FROM lectures l
      JOIN sections sec ON sec.id = l.section_id
      JOIN enrollments e ON e.section_id = sec.id AND e.status = 'active'
      JOIN students st ON st.id = e.student_id
      LEFT JOIN attendance a
        ON a.lecture_id = l.id AND a.student_id = e.student_id
      WHERE $eligibleLecturePredicate AND $eligibleStudentPredicate
        $instructorClause
      GROUP BY substr(l.lecture_date, 1, 7)
      ORDER BY month DESC
      LIMIT ?
      ''',
      [?instructorId, months],
    );
    return rows.map(AttendanceTrendPoint.fromMap).toList().reversed.toList();
  }
}
