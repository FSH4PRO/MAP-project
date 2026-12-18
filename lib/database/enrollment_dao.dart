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

  Future<Enrollment?> findById(
    int id, {
    DatabaseExecutor? executor,
  }) async {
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
  Future<void> restore(
    int id, {
    DatabaseExecutor? executor,
  }) async {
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
