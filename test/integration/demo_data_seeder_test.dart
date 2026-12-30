import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/instructor_dao.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/database/subject_dao.dart';
import 'package:final_project/database/user_dao.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/section.dart';
import 'package:final_project/models/subject.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../tool/demo_data_seeder.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper database;
  late DemoDataSeeder seeder;
  setUp(() async {
    database = DatabaseHelper.forTesting();
    seeder = DemoDataSeeder(database);
    await database.database;
  });
  tearDown(() => database.close());

  test(
    'seed is repeatable and creates the required connected dataset',
    () async {
      final first = await seeder.seed();
      final second = await seeder.seed();

      expect(first['users'], 13);
      expect(first['instructors'], 10);
      expect(first['students'], 100);
      expect(first['subjects'], 25);
      expect(first['sections'], 30);
      expect(first['enrollments'], 600);
      expect(first['lectures'], 60);
      expect(first['attendance'], 576);
      expect(second['users'], first['users']);
      expect(second['students'], first['students']);
      expect(second['sections'], first['sections']);
      expect(second['lectures'], first['lectures']);
      expect(second['inserted_users'] ?? 0, 0);
      expect(second['inserted_attendance'] ?? 0, 0);

      final login = UserDao(database);
      final demoAdmin = await login.findByUsername('demo_admin');
      final demoInstructor = await login.findByUsername('demo_instructor10');
      expect(demoAdmin, isNotNull);
      expect(demoInstructor, isNotNull);
      const hasher = PasswordHasher();
      expect(hasher.verify(demoPassword, demoAdmin!.passwordHash), isTrue);
      expect(hasher.verify(demoPassword, demoInstructor!.passwordHash), isTrue);
    },
  );

  test('demo reset preserves unrelated user records', () async {
    final users = UserDao(database);
    await users.insert(
      const User(
        username: 'real_user',
        passwordHash: 'opaque-test-hash',
        fullName: 'Real User',
        role: UserRole.admin,
      ),
    );
    await seeder.seed();

    final removed = await seeder.resetDemoData();
    expect(removed['users'], 13);
    expect(removed['students'], 100);
    expect(await users.findByUsername('real_user'), isNotNull);
    expect(await users.findByUsername('demo_admin'), isNull);
  });

  test(
    'reset refuses when demo instructor data is linked to a real subject',
    () async {
      await seeder.seed();
      final realSubjectId = await SubjectDao(database).insert(
        const Subject(
          subjectCode: 'QA-REAL',
          subjectName: 'Real course',
          creditHours: 1,
        ),
      );
      final demoInstructor = (await InstructorDao(database).findAllInfo())
          .firstWhere((item) => item.employeeNumber == 'DEMO-INS-001');
      await SectionDao(database).insert(
        Section(
          subjectId: realSubjectId,
          instructorId: demoInstructor.id,
          sectionNumber: '99',
          semester: 'الأول',
          academicYear: '2026-2027',
        ),
      );

      await expectLater(seeder.resetDemoData(), throwsA(isA<StateError>()));
      expect(await UserDao(database).findByUsername('demo_admin'), isNotNull);
      expect(await SubjectDao(database).findById(realSubjectId), isNotNull);
    },
  );
}
