import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/instructor_dao.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/database/subject_dao.dart';
import 'package:final_project/database/user_dao.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/auth_service.dart';
import 'package:final_project/services/instructor_service.dart';
import 'package:final_project/services/section_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/services/subject_service.dart';
import 'package:final_project/services/user_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper database;
  late SessionContext session;
  late UserDao users;
  late InstructorDao instructors;
  late SubjectDao subjects;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    database = DatabaseHelper.forTesting();
    session = SessionContext()
      ..start(
        const User(
          id: 1,
          username: 'admin',
          passwordHash: 'hash',
          fullName: 'مدير النظام',
          role: UserRole.admin,
        ),
      );
    users = UserDao(database);
    instructors = InstructorDao(database);
    subjects = SubjectDao(database);
  });

  tearDown(() => database.close());

  test(
    'user, instructor, and section text and numeric fields are preserved',
    () async {
      final userService = UserService(
        userDao: users,
        db: database,
        session: session,
        hasher: const PasswordHasher(iterations: 1),
      );
      final user = await userService.createUser(
        fullName: 'محمد Ahmad',
        username: 'arabic_admin',
        password: 'secret1',
        confirmPassword: 'secret1',
        role: UserRole.admin,
      );
      expect(user.fullName, 'محمد Ahmad');

      final instructorService = InstructorService(
        userDao: users,
        instructorDao: instructors,
        db: database,
        session: session,
        hasher: const PasswordHasher(iterations: 1),
      );
      final instructor = await instructorService.createInstructor(
        fullName: 'كرة Basketball',
        username: 'coach_1',
        password: 'secret1',
        confirmPassword: 'secret1',
        employeeNumber: '٠١٢٣',
      );
      expect(instructor.fullName, 'كرة Basketball');
      expect(instructor.employeeNumber, '0123');

      final editedInstructor = await instructorService.updateInstructor(
        instructorId: instructor.id,
        fullName: 'مدرب Coach',
        employeeNumber: '۰۴۵۶',
      );
      expect(editedInstructor.fullName, 'مدرب Coach');
      expect(editedInstructor.employeeNumber, '0456');

      final subject =
          await SubjectService(
            subjectDao: subjects,
            db: database,
            session: session,
          ).createSubject(
            subjectCode: 'SPT١٠١',
            subjectName: 'رياضة Sports',
            creditHours: 2,
          );
      final sectionService = SectionService(
        sectionDao: SectionDao(database),
        subjectDao: subjects,
        instructorDao: instructors,
        db: database,
        session: session,
      );
      final section = await sectionService.createSection(
        subjectId: subject.id!,
        instructorId: instructor.id,
        sectionNumber: '٠١',
        semester: 'الأول',
        academicYear: '٢٠٢٦-٢٠٢٧',
      );
      expect(section.sectionNumber, '01');
      expect(section.academicYear, '2026-2027');
      expect(
        (await sectionService.listSections(query: 'رياضة')).single.id,
        section.id,
      );

      final editedSection = await sectionService.updateSection(
        id: section.id!,
        subjectId: subject.id!,
        instructorId: instructor.id,
        sectionNumber: '۰۲',
        semester: 'الأول',
        academicYear: '۲۰۲۷-۲۰۲۸',
      );
      expect(editedSection.sectionNumber, '02');
      expect(editedSection.academicYear, '2027-2028');
    },
  );
}
