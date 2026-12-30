import 'package:final_project/errors/app_exception.dart';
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
    'Arabic and mixed student/subject data validates, saves and reloads',
    () async {
      expect(await context.auth.needsFirstRun(), isTrue);
      await context.createAdmin();
      expect(await context.auth.needsFirstRun(), isFalse);
      await context.login();

      final student = await context.students.createStudent(
        studentNumber: 'QA1001',
        fullName: 'محمد Ahmad',
        phone: '٠٩٩١٢٣٤٥٦٧',
        enrollmentYear: '٢٠٢٤',
      );
      expect(student.phone, '0991234567');
      expect(student.enrollmentYear, 2024);

      final subject = await context.subjects.createSubject(
        subjectCode: 'QA-١٠١',
        subjectName: 'كرة السلة / Basketball',
        creditHours: 3,
      );
      expect(subject.subjectCode, 'QA-101');
      expect(
        (await context.students.listStudents(query: 'محمد')).single.id,
        student.id,
      );
      expect(
        (await context.subjects.listSubjects(query: 'كرة السلة')).single.id,
        subject.id,
      );

      final updated = await context.students.updateStudent(
        id: student.id!,
        studentNumber: student.studentNumber,
        fullName: 'Mohammad أحمد',
        phone: '۰۹۹۱۲۳۴۵۶۷',
        enrollmentYear: '۲۰۲۳',
      );
      expect(updated.fullName, 'Mohammad أحمد');
      expect(updated.phone, '0991234567');
      expect(updated.enrollmentYear, 2023);

      context.auth.logout();
      expect(
        context.auth.login('qa_admin', 'wrong-password'),
        throwsA(isA<ValidationException>()),
      );
      await context.login();
      final persisted = await context.students.listStudents(
        query: 'Mohammad أحمد',
      );
      expect(persisted, hasLength(1));
      expect(persisted.single.id, student.id);

      expect(
        context.students.createStudent(
          studentNumber: 'bad number',
          fullName: 'اسم صالح',
        ),
        throwsA(isA<ValidationException>()),
      );
    },
  );
}
