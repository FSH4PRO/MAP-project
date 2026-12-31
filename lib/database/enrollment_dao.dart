import 'package:sqflite/sqflite.dart';

import '../models/enrollment.dart';
import 'database_helper.dart';

/// SQL only. Enrollment actions and permissions belong to EnrollmentService.
class EnrollmentDao {
  EnrollmentDao(this._helper);
  final DatabaseHelper _helper;

  static const String _select = '''
    SELECT e.id, e.student_id, e.section_id, e.enrolled_at, e.status,
           st.student_number, st.full_name AS student_name,
           st.email AS student_email
    FROM enrollments e
    JOIN students st ON st.id = e.student_id
  ''';

  Future<DatabaseExecutor> _db(DatabaseExecutor? executor) async =>
      executor ?? await _helper.database;

  Future<List<Enrollment>> findForSection(
    int sectionId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '$_select WHERE e.section_id = ? '
      'ORDER BY st.full_name COLLATE NOCASE, e.id',
      [sectionId],
    );
    return rows.map(Enrollment.fromMap).toList();
  }

  Future<List<Enrollment>> findForSectionRoster(
    int sectionId, {
    bool includeWithdrawn = false,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final statusClause = includeWithdrawn ? '' : "AND e.status = 'active'";
    final rows = await db.rawQuery(
      '$_select WHERE e.section_id = ? $statusClause '
      'AND st.is_active = 1 '
      'ORDER BY st.full_name COLLATE NOCASE, st.id',
      [sectionId],
    );
    return rows.map(Enrollment.fromMap).toList();
  }

  Future<List<Enrollment>> findForStudent(
    int studentId, {
    int? instructorId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '''
      SELECT e.id, e.student_id, e.section_id, e.enrolled_at, e.status,
             st.student_number, st.full_name AS student_name,
             st.email AS student_email
      FROM enrollments e
      JOIN students st ON st.id = e.student_id
      WHERE e.student_id = ?
        ${instructorId == null ? '' : 'AND e.section_id IN (SELECT id FROM sections WHERE instructor_id = ?)'}
      ORDER BY e.enrolled_at DESC, e.id DESC
      ''',
      [studentId, ?instructorId],
    );
    return rows.map(Enrollment.fromMap).toList();
  }

  Future<Enrollment?> findById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    final rows = await db.rawQuery('$_select WHERE e.id = ? LIMIT 1', [id]);
    return rows.isEmpty ? null : Enrollment.fromMap(rows.first);
  }

  Future<Enrollment?> findByStudentAndSection({
    required int studentId,
    required int sectionId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.query(
      'enrollments',
      where: 'student_id = ? AND section_id = ?',
      whereArgs: [studentId, sectionId],
      limit: 1,
    );
    return rows.isEmpty ? null : Enrollment.fromMap(rows.first);
  }

  /// True when the student is already active in ANOTHER section of the same
  /// subject in the same semester and year as [sectionId].
  Future<bool> hasSameSubjectEnrollment({
    required int studentId,
    required int sectionId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '''
      SELECT 1
      FROM sections target
      JOIN sections other ON other.subject_id = target.subject_id
        AND other.semester = target.semester
        AND other.academic_year = target.academic_year
        AND other.id <> target.id
      JOIN enrollments e ON e.section_id = other.id
      WHERE target.id = ? AND e.student_id = ? AND e.status = 'active'
      LIMIT 1
      ''',
      [sectionId, studentId],
    );
    return rows.isNotEmpty;
  }

  Future<int> insert(
    Enrollment enrollment, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    return db.insert('enrollments', enrollment.toMap());
  }

  Future<void> setStatus(
    int id,
    String status, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    await db.update(
      'enrollments',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Re-activating an old enrollment keeps the UNIQUE student/section pair.
  /// The registration timestamp is refreshed to reflect the new registration.
  Future<void> restore(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    await db.rawUpdate(
      "UPDATE enrollments SET status = 'active', "
      'enrolled_at = CURRENT_TIMESTAMP WHERE id = ?',
      [id],
    );
  }

  Future<void> deleteById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    await db.delete('enrollments', where: 'id = ?', whereArgs: [id]);
  }
}
