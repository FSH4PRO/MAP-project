import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/utils/date_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/integration_context.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late IntegrationContext context;
  late int own; // section of instructor A
  late int other; // section of instructor B, same subject
  late int student;
  late int stranger; // enrolled nowhere

  String day(int offset) =>
      DateHelpers.formatDate(DateTime.now().add(Duration(days: offset)));

  Future<void> as(String username) async {
    context.auth.logout();
    await context.auth.login(username, testPassword);
  }

  Future<int> lecture(int section, int offset, String start, String end) async =>
      (await context.lectures.createLecture(
        sectionId: section,
        lectureDate: day(offset),
        startTime: start,
        endTime: end,
      )).id!;

  setUp(() async {
    context = IntegrationContext();
    await context.open();
    await context.createAdmin();
    await context.login();
    await context.users.createUser(
      fullName: 'موظف التسجيل',
      username: 'registrar',
      password: testPassword,
      confirmPassword: testPassword,
      role: UserRole.registrar,
    );
    final subject = await context.subjects.createSubject(
      subjectCode: 'CS101',
      subjectName: 'برمجة',
      creditHours: 3,
    );
    Future<int> section(String username, String number) async {
      final instructor = await context.instructors.createInstructor(
        fullName: username,
        username: username,
        password: testPassword,
        confirmPassword: testPassword,
      );
      return (await context.sections.createSection(
        subjectId: subject.id!,
        instructorId: instructor.id,
        sectionNumber: number,
        semester: 'الأول',
        academicYear: testAcademicYear(),
      )).id!;
    }

    own = await section('teacher_a', '1');
    other = await section('teacher_b', '2');
    student = (await context.students.createStudent(
      studentNumber: 'S1',
      fullName: 'طالب مسجل',
    )).id!;
    stranger = (await context.students.createStudent(
      studentNumber: 'S2',
      fullName: 'طالب آخر',
    )).id!;
    await context.enrollments.enrollStudent(
      studentId: student,
      sectionId: own,
    );
  });
  tearDown(() => context.dispose());

  test('registrar can create and cancel lectures', () async {
    await as('registrar');
    final id = await lecture(own, 1, '09:00', '10:00');
    await context.lectures.cancelLecture(id);
  });

  test('instructor gets only own sections for the lecture form', () async {
    await as('teacher_a');
    final sections = await context.sections.listForLectureForm();
    expect(sections.map((s) => s.id).toList(), [own]);
  });

  test('instructor cannot take over another instructor lecture', () async {
    final id = await lecture(other, 1, '09:00', '10:00');
    await as('teacher_a');
    await expectLater(
      context.lectures.updateLecture(
        id: id,
        sectionId: own,
        lectureDate: day(1),
        startTime: '09:00',
        endTime: '10:00',
      ),
      throwsA(isA<PermissionException>()),
    );
  });

  test('overlap is rejected, back-to-back is accepted', () async {
    await lecture(own, 1, '09:00', '10:00');
    await lecture(own, 1, '10:00', '11:00');
    await expectLater(
      lecture(own, 1, '09:30', '10:30'),
      throwsA(isA<ConflictException>()),
    );
  });

  test('cancelled lecture cannot be restored into a used slot', () async {
    final first = await lecture(own, 1, '09:00', '10:00');
    await context.lectures.cancelLecture(first);
    await lecture(own, 1, '09:00', '10:00');
    await expectLater(
      context.lectures.restoreLecture(first),
      throwsA(isA<ConflictException>()),
    );
  });

  test('no attendance before the lecture starts', () async {
    final id = await lecture(own, 1, '09:00', '10:00');
    await as('teacher_a');
    await expectLater(
      context.attendance.getEnrolledStudentsForLecture(id),
      throwsA(isA<ValidationException>()),
    );
  });

  test('saving the roster again keeps notes', () async {
    final id = await lecture(own, -1, '09:00', '10:00');
    await as('teacher_a');
    Attendance row(String status, [String? notes]) => Attendance(
      lectureId: id,
      studentId: student,
      attendanceStatus: status,
      notes: notes,
    );
    await context.attendance.saveLectureAttendance([row('late', 'ازدحام')]);
    await context.attendance.saveLectureAttendance([row('present')]);
    final saved = await context.attendance.getAttendanceByLecture(id);
    expect(saved.single.notes, 'ازدحام');
  });

  test('instructor sees only own students', () async {
    await as('teacher_a');
    final list = await context.students.listStudents();
    expect(list.map((s) => s.id).toList(), [student]);
    expect(await context.students.listStudentEnrollments(stranger), isEmpty);
    await expectLater(
      context.enrollments.forSection(other),
      throwsA(isA<PermissionException>()),
    );
  });

  test('one section per subject per semester', () async {
    await expectLater(
      context.enrollments.enrollStudent(studentId: student, sectionId: other),
      throwsA(isA<ConflictException>()),
    );
  });

  test('limits: credit hours, blank password, topic length', () async {
    await expectLater(
      context.subjects.createSubject(
        subjectCode: 'CS999',
        subjectName: 'مادة',
        creditHours: 13,
      ),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      context.users.createUser(
        fullName: 'مستخدم',
        username: 'blank',
        password: '      ',
        confirmPassword: '      ',
        role: UserRole.supervisor,
      ),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      context.lectures.createLecture(
        sectionId: own,
        lectureDate: day(1),
        startTime: '09:00',
        endTime: '10:00',
        topic: 'x' * 501,
      ),
      throwsA(isA<ValidationException>()),
    );
  });
}
