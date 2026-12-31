import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/integration_context.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late IntegrationContext context;
  setUp(() async {
    context = IntegrationContext();
    await context.open();
  });
  tearDown(() => context.dispose());

  test(
    'registrar creates section enrollment and restores a withdrawal',
    () async {
      await context.createAdmin();
      await context.login();

      final instructor = await context.instructors.createInstructor(
        fullName: 'مدرّس الاختبار',
        username: 'qa_instructor',
        password: testPassword,
        confirmPassword: testPassword,
        employeeNumber: 'QA-INS-1',
        specialization: 'كرة السلة',
      );
      final registrar = await context.users.createUser(
        fullName: 'موظف التسجيل',
        username: 'qa_registrar',
        password: testPassword,
        confirmPassword: testPassword,
        role: UserRole.registrar,
      );
      final student = await context.students.createStudent(
        studentNumber: 'QA2001',
        fullName: 'ليان خالد',
      );
      final subject = await context.subjects.createSubject(
        subjectCode: 'QA-201',
        subjectName: 'كرة السلة',
        creditHours: 2,
      );
      final section = await context.sections.createSection(
        subjectId: subject.id!,
        instructorId: instructor.id,
        sectionNumber: '01',
        semester: 'الأول',
        academicYear: testAcademicYear(),
      );

      context.auth.logout();
      await context.auth.login(registrar.username, testPassword);
      final enrollment = await context.enrollments.enrollStudent(
        studentId: student.id!,
        sectionId: section.id!,
      );
      expect(enrollment.isActive, isTrue);
      expect(
        (await context.enrollments.listSectionEnrollments(
          section.id!,
        )).single.studentNumber,
        student.studentNumber,
      );
      expect(
        context.enrollments.enrollStudent(
          studentId: student.id!,
          sectionId: section.id!,
        ),
        throwsA(isA<ConflictException>()),
      );

      await context.enrollments.withdrawEnrollment(enrollment.id!);
      expect(
        (await context.enrollments.listSectionEnrollments(
          section.id!,
        )).single.isActive,
        isFalse,
      );
      await context.enrollments.restoreEnrollment(enrollment.id!);
      expect(
        (await context.enrollments.forSection(section.id!)).single.isActive,
        isTrue,
      );

      expect(
        context.users.setActive(registrar.id!, false),
        throwsA(isA<PermissionException>()),
      );
      context.auth.logout();
      await context.auth.login(registrar.username, testPassword);
      expect(
        (await context.enrollments.listSectionEnrollments(
          section.id!,
        )).single.id,
        enrollment.id,
      );
    },
  );
}
