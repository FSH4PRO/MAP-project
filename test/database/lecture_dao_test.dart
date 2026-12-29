import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/lecture_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('lecture query maps subject ID through its section relationship', () async {
    final helper = DatabaseHelper.forTesting();
    final db = await helper.database;
    final userId = await db.insert('users', {
      'username': 'lecture-instructor',
      'password_hash': 'hash',
      'full_name': 'Lecture Instructor',
      'user_type': 'instructor',
    });
    final instructorId = await db.insert('instructors', {'user_id': userId});
    final firstSubjectId = await db.insert('subjects', {
      'subject_code': 'PHY-11',
      'subject_name': 'Physics',
    });
    final secondSubjectId = await db.insert('subjects', {
      'subject_code': 'PHY-22',
      'subject_name': 'Physics',
    });
    Future<int> addLecture(int subjectId, String sectionNumber) async {
      final sectionId = await db.insert('sections', {
        'subject_id': subjectId,
        'instructor_id': instructorId,
        'section_number': sectionNumber,
        'semester': 'Fall',
        'academic_year': '2026-2027',
      });
      return db.insert('lectures', {
        'section_id': sectionId,
        'lecture_date': '2026-10-10',
        'start_time': '09:00',
        'end_time': '10:00',
      });
    }

    final firstLectureId = await addLecture(firstSubjectId, '11');
    await addLecture(secondSubjectId, '22');

    final lectures = await LectureDao(helper).findAll(
      subjectId: firstSubjectId,
    );

    expect(lectures.map((lecture) => lecture.id), [firstLectureId]);
    expect(lectures.single.subjectId, firstSubjectId);
    expect(lectures.single.subjectName, 'Physics');
    final options = await LectureDao(helper).findFilterSubjects();
    expect(options.map((option) => option.label), [
      'PHY-11 · Physics',
      'PHY-22 · Physics',
    ]);
    await helper.close();
  });
}
