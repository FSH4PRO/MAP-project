import 'package:sqflite/sqflite.dart';

import '../models/section.dart';
import '../utils/arabic_text.dart';
import 'database_helper.dart';

/// SQL only. Section rules and permissions belong to SectionService.
class SectionDao {
  SectionDao(this._helper);
  final DatabaseHelper _helper;

  static const String _select = '''
    SELECT s.id, s.subject_id, s.instructor_id, s.section_number,
           s.semester, s.academic_year,
           sub.subject_code, sub.subject_name,
           u.full_name AS instructor_name,
           (SELECT COUNT(*) FROM enrollments e
            WHERE e.section_id = s.id AND e.status = 'active')
             AS enrolled_count
    FROM sections s
    JOIN subjects sub ON sub.id = s.subject_id
    JOIN instructors i ON i.id = s.instructor_id
    JOIN users u ON u.id = i.user_id
  ''';

  Future<DatabaseExecutor> _db(DatabaseExecutor? executor) async =>
      executor ?? await _helper.database;

  Future<List<Section>> findAll({
    String? query,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '$_select ORDER BY s.academic_year DESC, s.semester, '
      'sub.subject_name COLLATE NOCASE, s.section_number',
    );
    final sections = rows.map(Section.fromMap).toList();
    final needle = normalizeSearchText(query?.trim() ?? '');
    if (needle.isEmpty) return sections;

    return sections.where((section) {
      final haystack = normalizeSearchText(
        '${section.subjectCode ?? ''} ${section.subjectName ?? ''} '
        '${section.sectionNumber} ${section.semester} '
        '${section.academicYear} ${section.instructorName ?? ''}',
      );
      return haystack.contains(needle);
    }).toList();
  }

  /// Total number of sections (dashboard).
  Future<int> count({DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM sections'),
        ) ??
        0;
  }

  Future<Section?> findById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    final rows = await db.rawQuery('$_select WHERE s.id = ? LIMIT 1', [id]);
    return rows.isEmpty ? null : Section.fromMap(rows.first);
  }

  Future<Section?> findByUniqueFields({
    required int subjectId,
    required String sectionNumber,
    required String semester,
    required String academicYear,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.query(
      'sections',
      where:
          'subject_id = ? AND section_number = ? COLLATE NOCASE '
          'AND semester = ? COLLATE NOCASE AND academic_year = ? COLLATE NOCASE',
      whereArgs: [subjectId, sectionNumber, semester, academicYear],
      limit: 1,
    );
    return rows.isEmpty ? null : Section.fromMap(rows.first);
  }

  Future<int> insert(Section section, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    return db.insert('sections', section.toMap());
  }

  Future<void> update(Section section, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    if (section.id == null) {
      throw ArgumentError('Section id is required for update');
    }
    await db.update(
      'sections',
      section.toMap(),
      where: 'id = ?',
      whereArgs: [section.id],
    );
  }

  Future<bool> hasRelatedRows(
    int sectionId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final enrollments =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM enrollments WHERE section_id = ?',
            [sectionId],
          ),
        ) ??
        0;
    final lectures =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM lectures WHERE section_id = ?',
            [sectionId],
          ),
        ) ??
        0;
    return enrollments > 0 || lectures > 0;
  }

  Future<void> deleteById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    await db.delete('sections', where: 'id = ?', whereArgs: [id]);
  }
}
