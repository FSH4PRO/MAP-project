import 'package:sqflite/sqflite.dart';

import 'package:final_project/database/attendance_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/enrollment_dao.dart';
import 'package:final_project/database/instructor_dao.dart';
import 'package:final_project/database/lecture_dao.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/database/subject_dao.dart';
import 'package:final_project/database/user_dao.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/enrollment.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/instructor.dart';
import 'package:final_project/models/lecture.dart';
import 'package:final_project/models/section.dart';
import 'package:final_project/models/student.dart';
import 'package:final_project/models/subject.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/auth_service.dart';

const demoPassword = 'DemoPass2026';
const _demoAttendanceNote = '[DEMO] Sample attendance';

class DemoDataSeeder {
  DemoDataSeeder(this._db)
    : _users = UserDao(_db),
      _instructors = InstructorDao(_db),
      _students = StudentDao(_db),
      _subjects = SubjectDao(_db),
      _sections = SectionDao(_db),
      _enrollments = EnrollmentDao(_db),
      _lectures = LectureDao(_db),
      _attendance = AttendanceDao(_db);

  final DatabaseHelper _db;
  final UserDao _users;
  final InstructorDao _instructors;
  final StudentDao _students;
  final SubjectDao _subjects;
  final SectionDao _sections;
  final EnrollmentDao _enrollments;
  final LectureDao _lectures;
  final AttendanceDao _attendance;
  final Map<String, int> _inserted = {};

  static const _instructorNames = [
    ('د. ليلى منصور', 'Sports Psychology'),
    ('د. عمر خالد', 'Training Science'),
    ('Maya Haddad', 'Basketball'),
    ('د. سامر ناصر', 'Football'),
    ('Noor Ibrahim', 'Athletics'),
    ('د. رامي يوسف', 'Sports Medicine'),
    ('Hala Ahmad', 'Swimming'),
    ('د. كريم عادل', 'Physical Education'),
    ('Rana Saleh', 'Volleyball'),
    ('د. فادي محمود', 'Sports Management'),
  ];

  static const _subjectNames = [
    'كرة السلة / Basketball',
    'كرة القدم / Football',
    'الكرة الطائرة / Volleyball',
    'السباحة / Swimming',
    'ألعاب القوى / Athletics',
    'علم النفس الرياضي / Sports Psychology',
    'الإدارة الرياضية / Sports Management',
    'التدريب الرياضي / Sports Training',
    'التشريح الرياضي / Sports Anatomy',
    'فسيولوجيا الجهد البدني / Exercise Physiology',
    'التغذية الرياضية / Sports Nutrition',
    'الإسعافات الأولية / First Aid',
    'اللياقة البدنية / Physical Fitness',
    'الجمباز / Gymnastics',
    'كرة اليد / Handball',
    'التنس / Tennis',
    'الريشة الطائرة / Badminton',
    'التخطيط للأنشطة / Activity Planning',
    'القياس والتقويم / Measurement and Evaluation',
    'التعلم الحركي / Motor Learning',
    'الوقاية من الإصابات / Injury Prevention',
    'التربية الصحية / Health Education',
    'التحكيم الرياضي / Sports Officiating',
    'أساسيات الحاسوب / Computer Fundamentals',
    'مهارات التواصل / Communication Skills',
  ];

  static const _studentNames = [
    'محمد أحمد',
    'ليان خالد',
    'محمد Ahmad',
    'سارة ناصر',
    'Omar Haddad',
    'نور إبراهيم',
    'ريم صالح',
    'Yousef Mansour',
    'جود عادل',
    'هبة محمود',
    'Ali Saleh',
    'رنا يوسف',
    'كريم سمير',
    'Mira Hassan',
    'تالا فادي',
    'زياد عمر',
    'Dana Khalil',
    'مريم سامر',
    'فراس أحمد',
    'Lina Nasser',
  ];

  Future<Map<String, int>> seed() async {
    _inserted.clear();
    final passwordHashes = List<String>.generate(
      13,
      (_) => const PasswordHasher().hash(demoPassword),
      growable: false,
    );
    final snapshot = await _db.runInTransaction((txn) async {
      final accountIds = await _seedAccounts(txn, passwordHashes);
      final students = await _seedStudents(txn);
      final subjects = await _seedSubjects(txn);
      final sections = await _seedSections(txn, subjects, accountIds);
      await _seedEnrollments(txn, sections, students);
      await _seedLecturesAndAttendance(
        txn,
        sections,
        accountIds['demo_admin']!,
      );
      return _demoCounts(txn);
    });
    return Map.unmodifiable({
      ...snapshot,
      for (final entry in _inserted.entries)
        'inserted_${entry.key}': entry.value,
    });
  }

  Future<Map<String, int>> _seedAccounts(
    DatabaseExecutor txn,
    List<String> passwordHashes,
  ) async {
    final ids = <String, int>{};
    final accounts =
        <
          ({
            String username,
            String fullName,
            UserRole role,
            String? employeeNumber,
            String? specialization,
          })
        >[
          (
            username: 'demo_admin',
            fullName: 'مدير النظام التجريبي / Demo Administrator',
            role: UserRole.admin,
            employeeNumber: null,
            specialization: null,
          ),
          (
            username: 'demo_registrar',
            fullName: 'موظف التسجيل التجريبي / Demo Registrar',
            role: UserRole.registrar,
            employeeNumber: null,
            specialization: null,
          ),
          (
            username: 'demo_supervisor',
            fullName: 'مشرف تجريبي / Demo Supervisor',
            role: UserRole.supervisor,
            employeeNumber: null,
            specialization: null,
          ),
          for (var index = 0; index < _instructorNames.length; index++)
            (
              username:
                  'demo_instructor${(index + 1).toString().padLeft(2, '0')}',
              fullName: _instructorNames[index].$1,
              role: UserRole.instructor,
              employeeNumber:
                  'DEMO-INS-${(index + 1).toString().padLeft(3, '0')}',
              specialization: _instructorNames[index].$2,
            ),
        ];

    for (var index = 0; index < accounts.length; index++) {
      final account = accounts[index];
      var user = await _users.findByUsername(account.username, executor: txn);
      if (user == null) {
        final email = '${account.username}@demo.invalid';
        final row = User(
          username: account.username,
          passwordHash: passwordHashes[index],
          fullName: account.fullName,
          email: email,
          role: account.role,
        );
        final id = await _users.insert(row, executor: txn);
        _countInserted('users');
        user = row.copyWith(id: id);
      } else if (user.role != account.role) {
        throw StateError(
          'Demo account ${account.username} exists with a different role; '
          'no data was changed.',
        );
      } else if (!user.isActive) {
        throw StateError(
          'Demo account ${account.username} is inactive; enable it before '
          'seeding so the tool does not overwrite your account state.',
        );
      }

      final userId = user.id!;
      ids[account.username] = userId;
      if (account.role != UserRole.instructor) continue;

      final instructorId = await _instructors.findIdByUserId(
        userId,
        executor: txn,
      );
      if (instructorId != null) {
        final linked = await txn.query(
          'instructors',
          columns: ['employee_number'],
          where: 'id = ?',
          whereArgs: [instructorId],
          limit: 1,
        );
        if (linked.single['employee_number'] != account.employeeNumber) {
          throw StateError(
            'Demo account ${account.username} has a different employee number; '
            'no data was changed.',
          );
        }
        ids[account.username] = instructorId;
        continue;
      }
      final occupied = await txn.query(
        'instructors',
        columns: ['user_id'],
        where: 'employee_number = ?',
        whereArgs: [account.employeeNumber],
        limit: 1,
      );
      if (occupied.isNotEmpty) {
        throw StateError(
          'Demo employee number ${account.employeeNumber} belongs to another '
          'account; no data was changed.',
        );
      }
      final newInstructorId = await _instructors.insert(
        Instructor(
          userId: userId,
          employeeNumber: account.employeeNumber,
          specialization: account.specialization,
        ),
        executor: txn,
      );
      _countInserted('instructors');
      ids[account.username] = newInstructorId;
    }
    return ids;
  }

  Future<List<Student>> _seedStudents(DatabaseExecutor txn) async {
    final students = <Student>[];
    final firstYear = DateTime.now().year;
    for (var index = 0; index < 100; index++) {
      final number = 'DEMO-STU-${(index + 1).toString().padLeft(4, '0')}';
      var student = await _students.findByNumber(number, executor: txn);
      if (student == null) {
        final baseName = _studentNames[index % _studentNames.length];
        final cohort = index ~/ _studentNames.length;
        final fullName = cohort == 0 ? baseName : '$baseName ${cohort + 1}';
        student = Student(
          studentNumber: number,
          fullName: fullName,
          email:
              'student${(index + 1).toString().padLeft(3, '0')}@demo.invalid',
          phone: '099${(1234000 + index).toString()}',
          department: 'علوم الرياضة / Sports Science',
          enrollmentYear: firstYear - index % 4,
          isActive: index % 25 != 0,
        );
        await _students.insert(student, executor: txn);
        _countInserted('students');
        student = (await _students.findByNumber(number, executor: txn))!;
      }
      students.add(student);
    }
    return students;
  }

  Future<List<Subject>> _seedSubjects(DatabaseExecutor txn) async {
    final subjects = <Subject>[];
    for (var index = 0; index < _subjectNames.length; index++) {
      final code = 'DEMO-SUB-${(index + 1).toString().padLeft(3, '0')}';
      var subject = await _subjects.findByCode(code, executor: txn);
      if (subject == null) {
        final row = Subject(
          subjectCode: code,
          subjectName: _subjectNames[index],
          creditHours: index % 3 + 1,
          department: 'علوم الرياضة / Sports Science',
        );
        await _subjects.insert(row, executor: txn);
        _countInserted('subjects');
        subject = await _subjects.findByCode(code, executor: txn);
      }
      subjects.add(subject!);
    }
    return subjects;
  }

  Future<List<Section>> _seedSections(
    DatabaseExecutor txn,
    List<Subject> subjects,
    Map<String, int> accountIds,
  ) async {
    final sections = <Section>[];
    final instructorIds = [
      for (var index = 0; index < _instructorNames.length; index++)
        accountIds['demo_instructor${(index + 1).toString().padLeft(2, '0')}']!,
    ];
    final year = DateTime.now().year;
    final academicYear = '$year-${year + 1}';

    for (var index = 0; index < 30; index++) {
      final subject = subjects[index % subjects.length];
      if (!subject.isActive) continue;
      final instructorId = instructorIds[index % instructorIds.length];
      final sectionNumber =
          'DEMO-SEC-${(index + 1).toString().padLeft(3, '0')}';
      final semester = const ['الأول', 'الثاني', 'الصيفي'][index % 3];
      var section = await _sections.findByUniqueFields(
        subjectId: subject.id!,
        sectionNumber: sectionNumber,
        semester: semester,
        academicYear: academicYear,
        executor: txn,
      );
      if (section == null) {
        final row = Section(
          subjectId: subject.id!,
          instructorId: instructorId,
          sectionNumber: sectionNumber,
          semester: semester,
          academicYear: academicYear,
        );
        final id = await _sections.insert(row, executor: txn);
        _countInserted('sections');
        section = await _sections.findById(id, executor: txn);
      } else if (section.instructorId != instructorId) {
        throw StateError(
          'Demo section $sectionNumber is assigned to another instructor; '
          'no data was changed.',
        );
      }
      sections.add(section!);
    }
    return sections;
  }

  Future<void> _seedEnrollments(
    DatabaseExecutor txn,
    List<Section> sections,
    List<Student> students,
  ) async {
    final activeStudents = students
        .where((student) => student.isActive)
        .toList(growable: false);
    for (var sectionIndex = 0; sectionIndex < sections.length; sectionIndex++) {
      final section = sections[sectionIndex];
      for (var offset = 0; offset < 20; offset++) {
        final student =
            activeStudents[(sectionIndex * 7 + offset) % activeStudents.length];
        final existing = await _enrollments.findByStudentAndSection(
          studentId: student.id!,
          sectionId: section.id!,
          executor: txn,
        );
        if (existing != null) continue;
        final withdrawn = (sectionIndex + offset) % 23 == 0;
        await _enrollments.insert(
          Enrollment(
            studentId: student.id!,
            sectionId: section.id!,
            status: withdrawn
                ? Enrollment.withdrawnStatus
                : Enrollment.activeStatus,
          ),
          executor: txn,
        );
        _countInserted('enrollments');
      }
    }
  }

  Future<void> _seedLecturesAndAttendance(
    DatabaseExecutor txn,
    List<Section> sections,
    int recordedBy,
  ) async {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    const statuses = ['present', 'absent', 'late', 'excused'];

    for (var index = 0; index < sections.length; index++) {
      final section = sections[index];
      final existing = await _lectures.findForSection(
        section.id!,
        executor: txn,
      );
      final pastTopic = 'DEMO: Attendance sample ${section.sectionNumber}';
      final futureTopic = 'DEMO: Upcoming session ${section.sectionNumber}';
      var pastLecture = existing.where((item) => item.topic == pastTopic);
      var futureLecture = existing.where((item) => item.topic == futureTopic);

      Lecture past;
      if (pastLecture.isNotEmpty) {
        past = pastLecture.first;
      } else {
        final date = todayDate.subtract(Duration(days: 30 + index));
        final id = await _lectures.insert(
          Lecture(
            sectionId: section.id!,
            lectureDate: date.toIso8601String().substring(0, 10),
            startTime: '08:00',
            endTime: '09:00',
            topic: pastTopic,
            status: Lecture.completedStatus,
          ),
          executor: txn,
        );
        _countInserted('lectures');
        past = (await _lectures.findById(id, executor: txn))!;
      }

      if (futureLecture.isEmpty) {
        final date = todayDate.add(Duration(days: 2 + index));
        await _lectures.insert(
          Lecture(
            sectionId: section.id!,
            lectureDate: date.toIso8601String().substring(0, 10),
            startTime: '11:00',
            endTime: '12:00',
            topic: futureTopic,
          ),
          executor: txn,
        );
        _countInserted('lectures');
      }

      if (past.isCancelled) continue;
      final activeRoster = await _attendance.findActiveStudentsForLecture(
        past.id!,
        executor: txn,
      );
      final existingAttendance = await _attendance.findByLecture(
        past.id!,
        executor: txn,
      );
      final recordedStudentIds = existingAttendance
          .map((record) => record.studentId)
          .toSet();
      for (
        var rosterIndex = 0;
        rosterIndex < activeRoster.length;
        rosterIndex++
      ) {
        final student = activeRoster[rosterIndex];
        if (recordedStudentIds.contains(student.id)) continue;
        await _attendance.insert(
          Attendance(
            lectureId: past.id!,
            studentId: student.id!,
            attendanceStatus: statuses[(index + rosterIndex) % statuses.length],
            notes: _demoAttendanceNote,
            recordedBy: recordedBy,
          ),
          executor: txn,
        );
        _countInserted('attendance');
      }
    }
  }

  Future<Map<String, int>> _demoCounts(DatabaseExecutor executor) async {
    const queries = <String, String>{
      'users':
          "SELECT COUNT(*) AS c FROM users WHERE substr(username, 1, 5) = 'demo_'",
      'instructors':
          "SELECT COUNT(*) AS c FROM instructors WHERE employee_number LIKE 'DEMO-INS-%'",
      'students':
          "SELECT COUNT(*) AS c FROM students WHERE student_number LIKE 'DEMO-STU-%'",
      'subjects':
          "SELECT COUNT(*) AS c FROM subjects WHERE subject_code LIKE 'DEMO-SUB-%'",
      'sections':
          "SELECT COUNT(*) AS c FROM sections WHERE section_number LIKE 'DEMO-SEC-%'",
      'enrollments': '''
        SELECT COUNT(*) AS c FROM enrollments e
        JOIN sections s ON s.id = e.section_id
        JOIN students st ON st.id = e.student_id
        WHERE s.section_number LIKE 'DEMO-SEC-%'
          AND st.student_number LIKE 'DEMO-STU-%'
        ''',
      'lectures':
          "SELECT COUNT(*) AS c FROM lectures WHERE topic LIKE 'DEMO:%'",
      'attendance':
          "SELECT COUNT(*) AS c FROM attendance WHERE notes = '$_demoAttendanceNote'",
    };
    final counts = <String, int>{};
    for (final entry in queries.entries) {
      final rows = await executor.rawQuery(entry.value);
      counts[entry.key] = Sqflite.firstIntValue(rows) ?? 0;
    }
    return counts;
  }

  Future<Map<String, int>> resetDemoData() => _db.runInTransaction((txn) async {
    await _assertSafeToReset(txn);
    final removed = <String, int>{};
    Future<void> delete(
      String key,
      String table,
      String where, [
      List<Object?>? whereArgs,
    ]) async {
      removed[key] = await txn.delete(
        table,
        where: where,
        whereArgs: whereArgs,
      );
    }

    await delete(
      'attendance',
      'attendance',
      "notes = ? AND lecture_id IN (SELECT id FROM lectures WHERE topic LIKE 'DEMO:%')",
      [_demoAttendanceNote],
    );
    await delete(
      'lectures',
      'lectures',
      "topic LIKE 'DEMO:%' AND section_id IN "
          "(SELECT id FROM sections WHERE section_number LIKE 'DEMO-SEC-%')",
    );
    await delete(
      'enrollments',
      'enrollments',
      "section_id IN (SELECT id FROM sections WHERE section_number LIKE 'DEMO-SEC-%') "
          "AND student_id IN (SELECT id FROM students WHERE student_number LIKE 'DEMO-STU-%')",
    );
    await delete(
      'sections',
      'sections',
      "section_number LIKE 'DEMO-SEC-%' AND subject_id IN "
          "(SELECT id FROM subjects WHERE subject_code LIKE 'DEMO-SUB-%')",
    );
    await delete('students', 'students', "student_number LIKE 'DEMO-STU-%'");
    await delete('subjects', 'subjects', "subject_code LIKE 'DEMO-SUB-%'");
    await delete(
      'instructors',
      'instructors',
      "employee_number LIKE 'DEMO-INS-%'",
    );
    await delete('users', 'users', "substr(username, 1, 5) = 'demo_'");
    return Map.unmodifiable(removed);
  });

  Future<void> _assertSafeToReset(DatabaseExecutor txn) async {
    const checks = <(String sql, String message)>[
      (
        "SELECT 1 FROM sections s JOIN subjects sub ON sub.id = s.subject_id "
            "WHERE sub.subject_code LIKE 'DEMO-SUB-%' "
            "AND s.section_number NOT LIKE 'DEMO-SEC-%' LIMIT 1",
        'A demo subject has a section not marked as demo.',
      ),
      (
        "SELECT 1 FROM sections s JOIN subjects sub ON sub.id = s.subject_id "
            "JOIN instructors i ON i.id = s.instructor_id "
            "WHERE s.section_number LIKE 'DEMO-SEC-%' "
            "AND (sub.subject_code NOT LIKE 'DEMO-SUB-%' "
            "OR i.employee_number NOT LIKE 'DEMO-INS-%') LIMIT 1",
        'A demo section now references non-demo academic data.',
      ),
      (
        "SELECT 1 FROM sections s JOIN subjects sub ON sub.id = s.subject_id "
            "JOIN lectures l ON l.section_id = s.id "
            "WHERE s.section_number LIKE 'DEMO-SEC-%' "
            "AND (sub.subject_code NOT LIKE 'DEMO-SUB-%' "
            "OR l.topic NOT LIKE 'DEMO:%') LIMIT 1",
        'A demo section contains a lecture not marked as demo.',
      ),
      (
        "SELECT 1 FROM sections s JOIN enrollments e ON e.section_id = s.id "
            "JOIN students st ON st.id = e.student_id "
            "WHERE s.section_number LIKE 'DEMO-SEC-%' "
            "AND st.student_number NOT LIKE 'DEMO-STU-%' LIMIT 1",
        'A demo section contains a non-demo student enrollment.',
      ),
      (
        "SELECT 1 FROM sections s JOIN subjects sub ON sub.id = s.subject_id "
            "JOIN lectures l ON l.section_id = s.id "
            "JOIN attendance a ON a.lecture_id = l.id "
            "JOIN students st ON st.id = a.student_id "
            "WHERE s.section_number LIKE 'DEMO-SEC-%' "
            "AND (sub.subject_code NOT LIKE 'DEMO-SUB-%' "
            "OR l.topic NOT LIKE 'DEMO:%' "
            "OR st.student_number NOT LIKE 'DEMO-STU-%' "
            "OR COALESCE(a.notes, '') <> ?) LIMIT 1",
        'A demo lecture has attendance that is not solely seeded demo data.',
      ),
      (
        "SELECT 1 FROM students st JOIN enrollments e ON e.student_id = st.id "
            "JOIN sections s ON s.id = e.section_id "
            "WHERE st.student_number LIKE 'DEMO-STU-%' "
            "AND s.section_number NOT LIKE 'DEMO-SEC-%' LIMIT 1",
        'A demo student is enrolled in a non-demo section.',
      ),
      (
        "SELECT 1 FROM students st JOIN attendance a ON a.student_id = st.id "
            "JOIN lectures l ON l.id = a.lecture_id "
            "WHERE st.student_number LIKE 'DEMO-STU-%' "
            "AND l.topic NOT LIKE 'DEMO:%' LIMIT 1",
        'A demo student has attendance on a non-demo lecture.',
      ),
      (
        "SELECT 1 FROM instructors i JOIN sections s ON s.instructor_id = i.id "
            "JOIN subjects sub ON sub.id = s.subject_id "
            "WHERE i.employee_number LIKE 'DEMO-INS-%' "
            "AND sub.subject_code NOT LIKE 'DEMO-SUB-%' LIMIT 1",
        'A demo instructor is assigned to a non-demo subject.',
      ),
      (
        "SELECT 1 FROM users u JOIN instructors i ON i.user_id = u.id "
            "WHERE substr(u.username, 1, 5) = 'demo_' "
            "AND i.employee_number NOT LIKE 'DEMO-INS-%' LIMIT 1",
        'A demo account has an instructor profile not marked as demo.',
      ),
      (
        "SELECT 1 FROM instructors i JOIN users u ON u.id = i.user_id "
            "WHERE i.employee_number LIKE 'DEMO-INS-%' "
            "AND substr(u.username, 1, 5) <> 'demo_' LIMIT 1",
        'A demo instructor account no longer has its demo username.',
      ),
      (
        "SELECT 1 FROM users u JOIN attendance a ON a.recorded_by = u.id "
            "JOIN lectures l ON l.id = a.lecture_id "
            "WHERE substr(u.username, 1, 5) = 'demo_' "
            "AND l.topic NOT LIKE 'DEMO:%' LIMIT 1",
        'A demo account recorded attendance outside the demo data.',
      ),
    ];
    for (final check in checks) {
      final args = check.$1.contains("COALESCE(a.notes, '') <> ?")
          ? <Object?>[_demoAttendanceNote]
          : const <Object?>[];
      if ((await txn.rawQuery(check.$1, args)).isNotEmpty) {
        throw StateError('${check.$2} Reset aborted without deleting data.');
      }
    }
  }

  void _countInserted(String table) {
    _inserted.update(table, (count) => count + 1, ifAbsent: () => 1);
  }
}
