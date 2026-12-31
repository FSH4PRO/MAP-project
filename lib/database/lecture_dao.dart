import 'package:sqflite/sqflite.dart';

import '../models/lecture.dart';
import '../utils/arabic_text.dart';
import 'database_helper.dart';

/// SQL only. Lecture validation and permission rules belong to LectureService.
class LectureDao {
  LectureDao(this._helper);
  final DatabaseHelper _helper;

  static const String _select = '''
    SELECT l.id, l.section_id, l.lecture_date, l.start_time, l.end_time,
           l.topic, l.status, l.created_at,
           sec.subject_id AS subject_id, sub.subject_name,
           sec.section_number, sec.semester,
           sec.academic_year, u.full_name AS instructor_name
    FROM lectures l
    JOIN sections sec ON sec.id = l.section_id
    JOIN subjects sub ON sub.id = sec.subject_id
    JOIN instructors i ON i.id = sec.instructor_id
    JOIN users u ON u.id = i.user_id
  ''';

  Future<DatabaseExecutor> _db(DatabaseExecutor? executor) async =>
      executor ?? await _helper.database;

  Future<List<Lecture>> findAll({
    String? query,
    int? instructorId,
    int? subjectId,
    String? dateFrom,
    String? dateTo,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final conditions = <String>[];
    final args = <Object?>[];
    if (instructorId != null) {
      conditions.add('sec.instructor_id = ?');
      args.add(instructorId);
    }
    if (subjectId != null) {
      conditions.add('sec.subject_id = ?');
      args.add(subjectId);
    }
    if (dateFrom != null) {
      conditions.add('l.lecture_date >= ?');
      args.add(dateFrom);
    }
    if (dateTo != null) {
      conditions.add('l.lecture_date <= ?');
      args.add(dateTo);
    }
    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final rows = await db.rawQuery(
      '$_select $where ORDER BY l.lecture_date, l.start_time, l.id',
      args,
    );
    final lectures = rows.map(Lecture.fromMap).toList();
    final needle = normalizeSearchText(query?.trim() ?? '');
    if (needle.isEmpty) return lectures;

    return lectures.where((lecture) {
      final haystack = normalizeSearchText(
        '${lecture.subjectName ?? ''} ${lecture.sectionNumber ?? ''} '
        '${lecture.lectureDate} ${lecture.startTime} ${lecture.endTime} '
        '${lecture.topic ?? ''} ${lecture.instructorName ?? ''}',
      );
      return haystack.contains(needle);
    }).toList();
  }

  /// Number of non-cancelled lectures on [date] (dashboard: today's lectures).
  Future<int> countByDate(
    String date, {
    int? instructorId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final instructorFilter = instructorId == null
        ? ''
        : 'AND sec.instructor_id = ?';
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*)
      FROM lectures l
      JOIN sections sec ON sec.id = l.section_id
      WHERE l.lecture_date = ? AND l.status <> 'cancelled' $instructorFilter
      ''',
      [date, if (instructorId != null) instructorId],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// Subjects that have lectures (options of the subject filter).
  Future<List<FilterOption>> findFilterSubjects({
    int? instructorId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final where = instructorId == null ? '' : 'WHERE sec.instructor_id = ?';
    final rows = await db.rawQuery('''
      SELECT DISTINCT sub.id AS id,
             sub.subject_code || ' · ' || sub.subject_name AS label
      FROM lectures l
      JOIN sections sec ON sec.id = l.section_id
      JOIN subjects sub ON sub.id = sec.subject_id
      $where
      ORDER BY sub.subject_code COLLATE NOCASE, sub.subject_name COLLATE NOCASE
      ''', instructorId == null ? const [] : [instructorId]);
    return rows
        .map((row) => FilterOption(row['id'] as int, row['label'] as String))
        .toList();
  }

  /// Instructors that have lectures (options of the instructor filter).
  Future<List<FilterOption>> findFilterInstructors({
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery('''
      SELECT DISTINCT i.id AS id, u.full_name AS label
      FROM lectures l
      JOIN sections sec ON sec.id = l.section_id
      JOIN instructors i ON i.id = sec.instructor_id
      JOIN users u ON u.id = i.user_id
      ORDER BY u.full_name COLLATE NOCASE
      ''');
    return rows
        .map((row) => FilterOption(row['id'] as int, row['label'] as String))
        .toList();
  }

  Future<List<Lecture>> findForSection(
    int sectionId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final rows = await db.rawQuery(
      '$_select WHERE l.section_id = ? '
      'ORDER BY l.lecture_date, l.start_time, l.id',
      [sectionId],
    );
    return rows.map(Lecture.fromMap).toList();
  }

  Future<Lecture?> findById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    final rows = await db.rawQuery('$_select WHERE l.id = ? LIMIT 1', [id]);
    return rows.isEmpty ? null : Lecture.fromMap(rows.first);
  }

  /// True when another non-cancelled lecture overlaps this time range in the
  /// same section. HH:mm is lexically sortable, so zero-padded times compare.
  Future<bool> hasTimeConflict({
    required int sectionId,
    required String lectureDate,
    required String startTime,
    required String endTime,
    int? excludeLectureId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            '''
            SELECT COUNT(*) FROM lectures
            WHERE section_id = ? AND lecture_date = ?
              AND status <> 'cancelled'
              AND start_time < ? AND end_time > ?
              AND id <> ?
            ''',
            [
              sectionId,
              lectureDate,
              endTime,
              startTime,
              excludeLectureId ?? -1,
            ],
          ),
        ) ??
        0;
    return count > 0;
  }

  /// Prevents one instructor from being scheduled in two sections at the
  /// same time on the same day.
  Future<bool> hasInstructorTimeConflict({
    required int instructorId,
    required String lectureDate,
    required String startTime,
    required String endTime,
    int? excludeLectureId,
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            '''
            SELECT COUNT(*)
            FROM lectures l
            JOIN sections s ON s.id = l.section_id
            WHERE s.instructor_id = ? AND l.lecture_date = ?
              AND l.status <> 'cancelled'
              AND l.start_time < ? AND l.end_time > ?
              AND l.id <> ?
            ''',
            [
              instructorId,
              lectureDate,
              endTime,
              startTime,
              excludeLectureId ?? -1,
            ],
          ),
        ) ??
        0;
    return count > 0;
  }

  Future<bool> hasAttendance(
    int lectureId, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM attendance WHERE lecture_id = ?',
            [lectureId],
          ),
        ) ??
        0;
    return count > 0;
  }

  Future<int> insert(Lecture lecture, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    return db.insert('lectures', lecture.toMap());
  }

  Future<void> update(Lecture lecture, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    if (lecture.id == null) {
      throw ArgumentError('Lecture id is required for update');
    }
    await db.update(
      'lectures',
      lecture.toMap(),
      where: 'id = ?',
      whereArgs: [lecture.id],
    );
  }

  Future<void> setStatus(
    int id,
    String status, {
    DatabaseExecutor? executor,
  }) async {
    final db = await _db(executor);
    await db.update(
      'lectures',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteById(int id, {DatabaseExecutor? executor}) async {
    final db = await _db(executor);
    await db.delete('lectures', where: 'id = ?', whereArgs: [id]);
  }
}
