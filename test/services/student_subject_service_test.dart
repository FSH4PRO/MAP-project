import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/database/subject_dao.dart';
import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/services/student_service.dart';
import 'package:final_project/services/subject_service.dart';
import 'package:final_project/utils/arabic_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper db;
  late SessionContext session;
  late StudentService students;
  late SubjectService subjects;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    db = DatabaseHelper.forTesting();
    session = SessionContext()
      ..start(
        const User(
          username: 'admin',
          passwordHash: 'hash',
          fullName: 'Admin',
          role: UserRole.admin,
        ),
      );
    students = StudentService(
      studentDao: StudentDao(db),
      db: db,
      session: session,
    );
    subjects = SubjectService(
      subjectDao: SubjectDao(db),
      db: db,
      session: session,
    );
  });

  tearDown(() async => db.close());

  test('duplicate student number and email are rejected', () async {
    await students.createStudent(
      studentNumber: 'S200',
      fullName: 'First Student',
      email: 'first@example.com',
    );

    await expectLater(
      students.createStudent(studentNumber: 'S200', fullName: 'Second Student'),
      throwsA(isA<ConflictException>()),
    );
    await expectLater(
      students.createStudent(
        studentNumber: 'S201',
        fullName: 'Third Student',
        email: 'first@example.com',
      ),
      throwsA(isA<ConflictException>()),
    );
  });

  test('editing a student keeps its own number and email', () async {
    final student = await students.createStudent(
      studentNumber: 'S202',
      fullName: 'Original Name',
      email: 'owner@example.com',
    );

    final updated = await students.updateStudent(
      id: student.id!,
      studentNumber: 'S202',
      fullName: 'Updated Name',
      email: 'owner@example.com',
    );

    expect(updated.fullName, 'Updated Name');
    expect(updated.studentNumber, 'S202');
  });

  test(
    'Arabic and mixed text persist while entered digits normalize',
    () async {
      final student = await students.createStudent(
        studentNumber: 'S٢٠٣',
        fullName: 'محمد Ahmad',
        phone: '٠٩٩١٢٣٤٥٦٧',
        enrollmentYear: '٢٠٢٦',
        department: 'رياضة Sports',
      );

      expect(student.studentNumber, 'S203');
      expect(student.fullName, 'محمد Ahmad');
      expect(student.phone, '0991234567');
      expect(student.enrollmentYear, 2026);
      expect((await StudentDao(db).search('محمد')).single.id, student.id);

      final edited = await students.updateStudent(
        id: student.id!,
        studentNumber: 'S٢٠٣',
        fullName: 'كرة Basketball',
        phone: '۰۹۹۱۲۳۴۵۶۷',
        enrollmentYear: '۲۰۲۷',
        department: 'رياضة Sports',
      );
      expect(edited.fullName, 'كرة Basketball');
      expect(edited.phone, '0991234567');
      expect(edited.enrollmentYear, 2027);
      expect((await StudentDao(db).search('كرة')).single.id, student.id);

      final subject = await subjects.createSubject(
        subjectCode: 'MAP١٠١',
        subjectName: 'كرة Basketball',
        creditHours: 3,
        department: 'رياضة Sports',
      );
      expect(subject.subjectCode, 'MAP101');
      expect(subject.subjectName, 'كرة Basketball');
      expect((await SubjectDao(db).search('كرة')).single.id, subject.id);
    },
  );

  Future<int> createEnrollment(int studentId, int subjectId) async {
    final raw = await db.database;
    final instructorUserId = await raw.insert('users', {
      'username': 'instructor$subjectId',
      'password_hash': 'hash',
      'full_name': 'Instructor',
      'user_type': 'instructor',
    });
    final instructorId = await raw.insert('instructors', {
      'user_id': instructorUserId,
    });
    final sectionId = await raw.insert('sections', {
      'subject_id': subjectId,
      'instructor_id': instructorId,
      'section_number': '01',
      'semester': 'الأول',
      'academic_year': '2026-2027',
    });
    return raw.insert('enrollments', {
      'student_id': studentId,
      'section_id': sectionId,
    });
  }

  test(
    'optional student values can be cleared and inactive state is preserved',
    () async {
      final student = await students.createStudent(
        studentNumber: 'S100',
        fullName: 'Student One',
        email: 'student@example.com',
        phone: '+963 900000000',
        department: 'Engineering',
        enrollmentYear: '2025',
      );
      await students.setActive(student.id!, false);

      await students.updateStudent(
        id: student.id!,
        studentNumber: student.studentNumber,
        fullName: student.fullName,
        email: '',
        phone: '',
        department: '',
        enrollmentYear: '',
      );

      final updated = await StudentDao(db).findById(student.id!);
      expect(updated!.email, isNull);
      expect(updated.phone, isNull);
      expect(updated.department, isNull);
      expect(updated.enrollmentYear, isNull);
      expect(updated.isActive, isFalse);
    },
  );

  test(
    'student deletion removes unreferenced rows and deactivates referenced rows',
    () async {
      final deletable = await students.createStudent(
        studentNumber: 'S101',
        fullName: 'No Relations',
      );
      expect(await students.deleteStudent(deletable.id!), DeleteResult.deleted);
      expect(await StudentDao(db).findById(deletable.id!), isNull);

      final referenced = await students.createStudent(
        studentNumber: 'S102',
        fullName: 'Has Enrollment',
      );
      final subject = await subjects.createSubject(
        subjectCode: 'CS101',
        subjectName: 'Computer Science',
        creditHours: 3,
      );
      await createEnrollment(referenced.id!, subject.id!);

      expect(
        await students.deleteStudent(referenced.id!),
        DeleteResult.deactivated,
      );
      expect(
        (await StudentDao(db).findById(referenced.id!))!.isActive,
        isFalse,
      );
    },
  );

  test('duplicate subject code is rejected', () async {
    await subjects.createSubject(
      subjectCode: 'CS200',
      subjectName: 'Algorithms',
      creditHours: 3,
    );

    await expectLater(
      subjects.createSubject(
        subjectCode: 'cs200',
        subjectName: 'Different Subject',
        creditHours: 2,
      ),
      throwsA(isA<ConflictException>()),
    );
  });

  test(
    'subject deletion removes unreferenced subjects and deactivates used subjects',
    () async {
      final deletable = await subjects.createSubject(
        subjectCode: 'TEMP1',
        subjectName: 'Temporary',
        creditHours: 1,
      );
      expect(await subjects.deleteSubject(deletable.id!), DeleteResult.deleted);

      final referenced = await subjects.createSubject(
        subjectCode: 'TEMP2',
        subjectName: 'Referenced',
        creditHours: 2,
      );
      await createEnrollment(
        (await students.createStudent(
          studentNumber: 'S300',
          fullName: 'Student',
        )).id!,
        referenced.id!,
      );

      expect(
        await subjects.deleteSubject(referenced.id!),
        DeleteResult.deactivated,
      );
      expect(
        (await SubjectDao(db).findById(referenced.id!))!.isActive,
        isFalse,
      );
    },
  );

  test(
    'subject department can be cleared and active state is preserved',
    () async {
      final subject = await subjects.createSubject(
        subjectCode: 'MATH1',
        subjectName: 'Mathematics',
        creditHours: 4,
        department: 'Science',
      );
      await subjects.setActive(subject.id!, false);
      await subjects.updateSubject(
        id: subject.id!,
        subjectCode: subject.subjectCode,
        subjectName: subject.subjectName,
        creditHours: subject.creditHours,
        department: '',
      );

      final updated = await SubjectDao(db).findById(subject.id!);
      expect(updated!.department, isNull);
      expect(updated.isActive, isFalse);
    },
  );

  test('student details include enrollments and attendance records', () async {
    final student = await students.createStudent(
      studentNumber: 'S103',
      fullName: 'Attendance Student',
    );
    final subject = await subjects.createSubject(
      subjectCode: 'CS102',
      subjectName: 'Databases',
      creditHours: 3,
    );
    await createEnrollment(student.id!, subject.id!);

    final raw = await db.database;
    final sectionId = (await raw.query('sections')).single['id'] as int;
    final lectureId = await raw.insert('lectures', {
      'section_id': sectionId,
      'lecture_date': '2026-11-17',
      'start_time': '09:00',
      'end_time': '10:00',
      'topic': 'SQL',
    });
    await raw.insert('attendance', {
      'lecture_id': lectureId,
      'student_id': student.id,
      'attendance_status': 'present',
    });

    final enrollmentRecords = await students.listStudentEnrollments(
      student.id!,
    );
    final attendanceRecords = await students.listStudentAttendance(student.id!);
    expect(enrollmentRecords, hasLength(1));
    expect(enrollmentRecords.single.subjectName, 'Databases');
    expect(attendanceRecords, hasLength(1));
    expect(attendanceRecords.single.status, 'present');
    expect(attendanceRecords.single.topic, 'SQL');
  });

  test('Arabic search normalization maps common letter variants', () {
    expect(normalizeArabic('إدارة الطّلبة'), normalizeArabic('اداره الطلبه'));
    expect(normalizeArabic('علي'), normalizeArabic('على'));
  });

  test(
    'student search supports numeric normalization and multiple terms',
    () async {
      await students.createStudent(
        studentNumber: '2025123',
        fullName: 'محمد علي',
      );

      expect(await students.listStudents(query: 'محمد ٢٠٢٥١٢٣'), hasLength(1));
    },
  );
}
