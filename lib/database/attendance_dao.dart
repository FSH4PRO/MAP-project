import 'package:sqflite/sqflite.dart';

import '../models/attendance.dart';
import '../models/student.dart';
import 'attendance_eligibility.dart';
import 'database_helper.dart';

class LectureSectionInfo {
  const LectureSectionInfo({
    required this.sectionId,
    required this.instructorId,
    required this.lectureStatus,
    required this.startsAt,
  });

  final int sectionId;
  final int instructorId;
  final String lectureStatus;

  /// `yyyy-MM-dd HH:mm`, local time.
  final String startsAt;
}

class AttendanceWithSectionInstructor {
  const AttendanceWithSectionInstructor({
    required this.attendance,
    required this.sectionInstructorId,
  });

  final Attendance attendance;
  final int sectionInstructorId;
}

class AttendanceDao {
  AttendanceDao(this._helper);
  final DatabaseHelper _helper;

  Future<DatabaseExecutor> _db(DatabaseExecutor? executor) async =>
      executor ?? await _helper.database;

  Future<LectureSectionInfo?> findLectureSectionInfo(
    int lectureId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '''
      SELECT l.section_id, s.instructor_id, l.status AS lecture_status,
             l.lecture_date || ' ' || l.start_time AS starts_at
      FROM lectures l
      JOIN sections s ON s.id = l.section_id
      WHERE l.id = ?
      LIMIT 1
      ''',
      [lectureId],
    );
    if (rows.isEmpty) return null;

    return LectureSectionInfo(
      sectionId: rows.first['section_id'] as int,
      instructorId: rows.first['instructor_id'] as int,
      lectureStatus: rows.first['lecture_status'] as String,
      startsAt: rows.first['starts_at'] as String,
    );
  }

  Future<bool> hasActiveEnrollment(
    int studentId,
    int sectionId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '''
      SELECT 1
      FROM enrollments
      JOIN students st ON st.id = enrollments.student_id
      WHERE student_id = ? AND section_id = ? AND status = ?
        AND $eligibleStudentPredicate
      LIMIT 1
      ''',
      [studentId, sectionId, 'active'],
    );
    return rows.isNotEmpty;
  }

  Future<List<Student>> findActiveStudentsForLecture(
    int lectureId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '''
      SELECT st.*
      FROM students st
      JOIN enrollments e ON e.student_id = st.id
      JOIN lectures l ON l.section_id = e.section_id
      WHERE l.id = ? AND e.status = 'active' AND $eligibleStudentPredicate
      ORDER BY st.full_name COLLATE NOCASE, st.id
      ''',
      [lectureId],
    );
    return rows.map(Student.fromMap).toList();
  }

  Future<int> insert(
    Attendance attendance, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    return db.insert('attendance', attendance.toMap());
  }

  Future<Attendance?> findById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    final rows = await db.query(
      'attendance',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Attendance.fromMap(rows.first);
  }

  Future<List<Attendance>> findByLecture(
    int lectureId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.query(
      'attendance',
      where: 'lecture_id = ?',
      whereArgs: [lectureId],
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(Attendance.fromMap).toList();
  }

  Future<List<Attendance>> findByStudent(
    int studentId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.query(
      'attendance',
      where: 'student_id = ?',
      whereArgs: [studentId],
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(Attendance.fromMap).toList();
  }

  Future<List<Attendance>> findFiltered(
    AttendanceFilter filter, {
    int? instructorId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final clauses = <String>[];
    final args = <Object?>[];
    void add(String clause, Object? value) {
      clauses.add(clause);
      args.add(value);
    }

    if (filter.lectureId != null) add('a.lecture_id = ?', filter.lectureId);
    if (filter.studentId != null) add('a.student_id = ?', filter.studentId);
    if (filter.subjectId != null) add('s.subject_id = ?', filter.subjectId);
    if (filter.sectionId != null) add('l.section_id = ?', filter.sectionId);
    if (filter.status != null) add('a.attendance_status = ?', filter.status);
    if (filter.fromDate != null) add('l.lecture_date >= ?', filter.fromDate);
    if (filter.toDate != null) add('l.lecture_date <= ?', filter.toDate);
    if (instructorId != null) add('s.instructor_id = ?', instructorId);
    final rows = await db.rawQuery('''
      SELECT a.* FROM attendance a
      JOIN lectures l ON l.id = a.lecture_id
      JOIN sections s ON s.id = l.section_id
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY l.lecture_date DESC, l.start_time DESC, a.id DESC
      ''', args);
    return rows.map(Attendance.fromMap).toList();
  }

  Future<AttendanceStatistics> statistics(
    AttendanceFilter filter, {
    int? instructorId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final clauses = <String>[eligibleLecturePredicate];
    final args = <Object?>[];
    final expectedArgs = <Object?>[];
    final statusArgs = <Object?>[];
    void add(String clause, Object? value) {
      clauses.add(clause);
      args.add(value);
    }

    if (filter.lectureId != null) add('l.id = ?', filter.lectureId);
    if (filter.subjectId != null) add('s.subject_id = ?', filter.subjectId);
    if (filter.sectionId != null) add('l.section_id = ?', filter.sectionId);
    if (filter.fromDate != null) add('l.lecture_date >= ?', filter.fromDate);
    if (filter.toDate != null) add('l.lecture_date <= ?', filter.toDate);
    if (instructorId != null) add('s.instructor_id = ?', instructorId);

    final studentClause = filter.studentId == null
        ? ''
        : 'AND e.student_id = ?';
    if (filter.studentId != null) expectedArgs.add(filter.studentId);
    final statusClause = filter.status == null
        ? ''
        : 'AND a.attendance_status = ?';
    if (filter.status != null) statusArgs.add(filter.status);

    final rows = await db.rawQuery(
      '''
      WITH eligible_lectures AS (
        SELECT l.id AS lecture_id, l.section_id
        FROM lectures l
        JOIN sections s ON s.id = l.section_id
        WHERE ${clauses.join(' AND ')}
      ), expected AS (
        SELECT el.lecture_id, e.student_id
        FROM eligible_lectures el
        JOIN enrollments e ON e.section_id = el.section_id AND e.status = 'active'
        JOIN students st ON st.id = e.student_id
        WHERE $eligibleStudentPredicate $studentClause
      )
      SELECT COUNT(ex.lecture_id) AS expected_sessions,
        COUNT(a.id) AS total,
        COALESCE(SUM(CASE WHEN a.attendance_status = 'present' THEN 1 ELSE 0 END), 0) AS present,
        COALESCE(SUM(CASE WHEN a.attendance_status = 'absent' THEN 1 ELSE 0 END), 0) AS absent,
        COALESCE(SUM(CASE WHEN a.attendance_status = 'late' THEN 1 ELSE 0 END), 0) AS late,
        COALESCE(SUM(CASE WHEN a.attendance_status = 'excused' THEN 1 ELSE 0 END), 0) AS excused,
        COALESCE(SUM(CASE
          WHEN all_statuses.attendance_status IN ('present', 'late') THEN 1
          ELSE 0
        END), 0) AS attended_sessions
      FROM expected ex
      LEFT JOIN attendance a ON a.lecture_id = ex.lecture_id
        AND a.student_id = ex.student_id
        $statusClause
      LEFT JOIN attendance all_statuses ON all_statuses.lecture_id = ex.lecture_id
        AND all_statuses.student_id = ex.student_id
      ''',
      [...args, ...expectedArgs, ...statusArgs],
    );
    return AttendanceStatistics.fromMap(rows.single);
  }

  Future<List<AttendanceWithSectionInstructor>> findByStudentForInstructor(
    int studentId,
    int instructorId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '''
      SELECT a.*, s.instructor_id AS section_instructor_id
      FROM attendance a
      JOIN lectures l ON l.id = a.lecture_id
      JOIN sections s ON s.id = l.section_id
      WHERE a.student_id = ? AND s.instructor_id = ?
      ORDER BY a.recorded_at DESC, a.id DESC
      ''',
      [studentId, instructorId],
    );
    return rows
        .map(
          (row) => AttendanceWithSectionInstructor(
            attendance: Attendance.fromMap(row),
            sectionInstructorId: row['section_instructor_id'] as int,
          ),
        )
        .toList();
  }

  Future<void> update(
    Attendance attendance, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    if (attendance.id == null) {
      throw ArgumentError('Attendance id is required for update');
    }
    await db.update(
      'attendance',
      attendance.toMap(),
      where: 'id = ?',
      whereArgs: [attendance.id],
    );
  }

  Future<void> setLectureCompleted(
    int lectureId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    await db.update(
      'lectures',
      {'status': 'completed'},
      where: 'id = ?',
      whereArgs: [lectureId],
    );
  }

  Future<void> deleteById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    await db.delete('attendance', where: 'id = ?', whereArgs: [id]);
  }
}
