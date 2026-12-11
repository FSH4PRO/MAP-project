import 'package:sqflite/sqflite.dart';

import '../models/attendance.dart';
import 'database_helper.dart';

class LectureSectionInfo {
  const LectureSectionInfo({
    required this.sectionId,
    required this.instructorId,
  });

  final int sectionId;
  final int instructorId;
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
      SELECT l.section_id, s.instructor_id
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
      WHERE student_id = ? AND section_id = ? AND status = ?
      LIMIT 1
      ''',
      [studentId, sectionId, 'active'],
    );
    return rows.isNotEmpty;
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

  Future<void> deleteById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    await db.delete('attendance', where: 'id = ?', whereArgs: [id]);
  }
}
