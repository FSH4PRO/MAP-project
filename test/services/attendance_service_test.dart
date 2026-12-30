import 'package:final_project/database/attendance_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/attendance_service.dart';
import 'package:final_project/services/student_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

enum _Instructor { first, second }

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class _AttendanceFixture {
  _AttendanceFixture({
    required this.db,
    required this.lectureDate,
    required this.roleUserIds,
    required this.secondInstructorUserId,
    required this.firstInstructorId,
    required this.secondInstructorId,
    required this.firstSectionId,
    required this.secondSectionId,
    required this.firstLectureId,
    required this.secondLectureId,
    required this.otherInstructorLectureId,
    required this.studentEnrolledInBothId,
    required this.firstSectionStudentIds,
    required this.studentWithoutEnrollmentId,
    required this.studentWithWithdrawnEnrollmentId,
  }) : attendanceDao = AttendanceDao(db),
       studentDao = StudentDao(db);

  final DatabaseHelper db;
  final String lectureDate;
  final AttendanceDao attendanceDao;
  final StudentDao studentDao;
  final Map<UserRole, int> roleUserIds;
  final int secondInstructorUserId;
  final int firstInstructorId;
  final int secondInstructorId;
  final int firstSectionId;
  final int secondSectionId;
  final int firstLectureId;
  final int secondLectureId;
  final int otherInstructorLectureId;
  final int studentEnrolledInBothId;
  final List<int> firstSectionStudentIds;
  final int studentWithoutEnrollmentId;
  final int studentWithWithdrawnEnrollmentId;

  static Future<_AttendanceFixture> create() async {
    final db = DatabaseHelper.forTesting();
    final raw = await db.database;

    Future<int> insertUser(String username, UserRole role) =>
        raw.insert('users', {
          'username': username,
          'password_hash': 'test-hash',
          'full_name': username,
          'user_type': role.dbValue,
        });

    final adminUserId = await insertUser('admin-test', UserRole.admin);
    final registrarUserId = await insertUser(
      'registrar-test',
      UserRole.registrar,
    );
    final firstInstructorUserId = await insertUser(
      'instructor-first-test',
      UserRole.instructor,
    );
    final secondInstructorUserId = await insertUser(
      'instructor-second-test',
      UserRole.instructor,
    );
    final supervisorUserId = await insertUser(
      'supervisor-test',
      UserRole.supervisor,
    );

    final firstInstructorId = await raw.insert('instructors', {
      'user_id': firstInstructorUserId,
    });
    final secondInstructorId = await raw.insert('instructors', {
      'user_id': secondInstructorUserId,
    });
    final firstSubjectId = await raw.insert('subjects', {
      'subject_code': 'ATT-FIRST',
      'subject_name': 'Attendance First Section',
    });
    final secondSubjectId = await raw.insert('subjects', {
      'subject_code': 'ATT-SECOND',
      'subject_name': 'Attendance Second Section',
    });
    final firstSectionId = await raw.insert('sections', {
      'subject_id': firstSubjectId,
      'instructor_id': firstInstructorId,
      'section_number': '01',
      'semester': 'Fall',
      'academic_year': '2026-2027',
    });
    final secondSectionId = await raw.insert('sections', {
      'subject_id': secondSubjectId,
      'instructor_id': secondInstructorId,
      'section_number': '01',
      'semester': 'Fall',
      'academic_year': '2026-2027',
    });
    final lectureDate = _dateOnly(
      DateTime.now().toLocal().subtract(const Duration(days: 2)),
    );

    Future<int> insertLecture(int sectionId, String topic) =>
        raw.insert('lectures', {
          'section_id': sectionId,
          'lecture_date': lectureDate,
          'start_time': '09:00',
          'end_time': '10:00',
          'topic': topic,
          'status': 'completed',
        });

    final firstLectureId = await insertLecture(firstSectionId, 'First lecture');
    final secondLectureId = await insertLecture(
      firstSectionId,
      'Second lecture',
    );
    final otherInstructorLectureId = await insertLecture(
      secondSectionId,
      'Other instructor lecture',
    );

    var studentSequence = 0;
    Future<int> insertStudent(String label) {
      studentSequence++;
      return raw.insert('students', {
        'student_number': 'ATT-${studentSequence.toString().padLeft(3, '0')}',
        'full_name': label,
      });
    }

    final studentEnrolledInBothId = await insertStudent('Student in both');
    final firstSectionStudentIds = <int>[
      studentEnrolledInBothId,
      await insertStudent('First section student two'),
      await insertStudent('First section student three'),
      await insertStudent('First section student four'),
    ];
    final studentWithoutEnrollmentId = await insertStudent(
      'Student without enrollment',
    );
    final studentWithWithdrawnEnrollmentId = await insertStudent(
      'Student with withdrawn enrollment',
    );

    Future<void> insertEnrollment(
      int studentId,
      int sectionId, {
      String status = 'active',
    }) async {
      await raw.insert('enrollments', {
        'student_id': studentId,
        'section_id': sectionId,
        'status': status,
      });
    }

    for (final studentId in firstSectionStudentIds) {
      await insertEnrollment(studentId, firstSectionId);
    }
    await insertEnrollment(studentEnrolledInBothId, secondSectionId);
    await insertEnrollment(
      studentWithWithdrawnEnrollmentId,
      firstSectionId,
      status: 'withdrawn',
    );

    return _AttendanceFixture(
      db: db,
      lectureDate: lectureDate,
      roleUserIds: {
        UserRole.admin: adminUserId,
        UserRole.registrar: registrarUserId,
        UserRole.instructor: firstInstructorUserId,
        UserRole.supervisor: supervisorUserId,
      },
      secondInstructorUserId: secondInstructorUserId,
      firstInstructorId: firstInstructorId,
      secondInstructorId: secondInstructorId,
      firstSectionId: firstSectionId,
      secondSectionId: secondSectionId,
      firstLectureId: firstLectureId,
      secondLectureId: secondLectureId,
      otherInstructorLectureId: otherInstructorLectureId,
      studentEnrolledInBothId: studentEnrolledInBothId,
      firstSectionStudentIds: firstSectionStudentIds,
      studentWithoutEnrollmentId: studentWithoutEnrollmentId,
      studentWithWithdrawnEnrollmentId: studentWithWithdrawnEnrollmentId,
    );
  }

  AttendanceService serviceFor(
    UserRole role, {
    _Instructor instructor = _Instructor.first,
  }) {
    final isSecondInstructor =
        role == UserRole.instructor && instructor == _Instructor.second;
    final userId = isSecondInstructor
        ? secondInstructorUserId
        : roleUserIds[role]!;
    final session = SessionContext()
      ..start(
        User(
          id: userId,
          username: 'test-${role.name}',
          passwordHash: 'test-hash',
          fullName: 'Test ${role.name}',
          role: role,
        ),
        instructorId: role != UserRole.instructor
            ? null
            : isSecondInstructor
            ? secondInstructorId
            : firstInstructorId,
      );
    return serviceWithSession(session);
  }

  AttendanceService serviceWithSession(SessionContext session) =>
      AttendanceService(
        attendanceDao: attendanceDao,
        studentDao: studentDao,
        db: db,
        session: session,
      );

  Attendance draft({
    int? id,
    int? lectureId,
    int? studentId,
    String status = 'present',
    String? notes,
    int? recordedBy,
  }) => Attendance(
    id: id,
    lectureId: lectureId ?? firstLectureId,
    studentId: studentId ?? studentEnrolledInBothId,
    attendanceStatus: status,
    notes: notes,
    recordedBy: recordedBy,
  );

  Future<int> insertAttendance({
    required int lectureId,
    required int studentId,
    String status = 'present',
    String? notes,
    int? recordedBy,
  }) async {
    final values = <String, Object?>{
      'lecture_id': lectureId,
      'student_id': studentId,
      'attendance_status': status,
      'recorded_by': recordedBy,
    };
    if (notes != null) values['notes'] = notes;
    return (await db.database).insert('attendance', values);
  }

  Future<Attendance?> storedAttendance(int id) => attendanceDao.findById(id);

  Future<List<Map<String, Object?>>> attendanceRows() async =>
      (await db.database).query('attendance');
}

void main() {
  late _AttendanceFixture fixture;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    fixture = await _AttendanceFixture.create();
  });

  tearDown(() async {
    await fixture.db.close();
  });

  group('Attendance create', () {
    test(
      'stores an active enrollment attendance and returns its generated ID',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final id = await service.createAttendance(
          fixture.draft(notes: 'Present at roll call'),
        );

        expect(id, greaterThan(0));
        final stored = await fixture.storedAttendance(id);
        expect(stored, isNotNull);
        expect(stored!.id, id);
        expect(stored.lectureId, fixture.firstLectureId);
        expect(stored.studentId, fixture.studentEnrolledInBothId);
        expect(stored.attendanceStatus, 'present');
        expect(stored.notes, 'Present at roll call');
        expect(stored.recordedAt, isNotNull);
        expect(await fixture.attendanceRows(), hasLength(1));
      },
    );

    test('accepts every schema-supported attendance status', () async {
      const statuses = ['present', 'absent', 'late', 'excused'];
      final service = fixture.serviceFor(UserRole.admin);
      final ids = <int>[];

      for (var index = 0; index < statuses.length; index++) {
        ids.add(
          await service.createAttendance(
            fixture.draft(
              studentId: fixture.firstSectionStudentIds[index],
              status: statuses[index],
            ),
          ),
        );
      }

      expect(ids.every((id) => id > 0), isTrue);
      for (var index = 0; index < statuses.length; index++) {
        expect(
          (await fixture.storedAttendance(ids[index]))!.attendanceStatus,
          statuses[index],
        );
      }
      expect(await fixture.attendanceRows(), hasLength(statuses.length));
    });

    test('rejects a nonexistent student without inserting a row', () async {
      final service = fixture.serviceFor(UserRole.admin);

      await expectLater(
        service.createAttendance(fixture.draft(studentId: 999999)),
        throwsA(isA<NotFoundException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('rejects a nonexistent lecture without inserting a row', () async {
      final service = fixture.serviceFor(UserRole.admin);

      await expectLater(
        service.createAttendance(fixture.draft(lectureId: 999999)),
        throwsA(isA<NotFoundException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('rejects missing and withdrawn active enrollment', () async {
      final service = fixture.serviceFor(UserRole.admin);

      await expectLater(
        service.createAttendance(
          fixture.draft(studentId: fixture.studentWithoutEnrollmentId),
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);

      await expectLater(
        service.createAttendance(
          fixture.draft(studentId: fixture.studentWithWithdrawnEnrollmentId),
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test(
      'rejects inactive students even when their enrollment is active',
      () async {
        final inactiveStudentId = fixture.firstSectionStudentIds.last;
        await (await fixture.db.database).update(
          'students',
          {'is_active': 0},
          where: 'id = ?',
          whereArgs: [inactiveStudentId],
        );
        final service = fixture.serviceFor(UserRole.admin);

        await expectLater(
          service.createAttendance(fixture.draft(studentId: inactiveStudentId)),
          throwsA(isA<ValidationException>()),
        );
        await expectLater(
          service.saveLectureAttendance([
            fixture.draft(studentId: inactiveStudentId),
          ]),
          throwsA(isA<ValidationException>()),
        );
        expect(await fixture.attendanceRows(), isEmpty);
      },
    );

    test(
      'instructor cannot create attendance in another instructor section',
      () async {
        final service = fixture.serviceFor(UserRole.instructor);

        await expectLater(
          service.createAttendance(
            fixture.draft(lectureId: fixture.otherInstructorLectureId),
          ),
          throwsA(isA<PermissionException>()),
        );
        expect(await fixture.attendanceRows(), isEmpty);
      },
    );

    test('registrar and logged-out users cannot create attendance', () async {
      final registrar = fixture.serviceFor(UserRole.registrar);
      await expectLater(
        registrar.createAttendance(fixture.draft()),
        throwsA(isA<PermissionException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);

      final loggedOut = fixture.serviceWithSession(SessionContext());
      await expectLater(
        loggedOut.createAttendance(
          fixture.draft(lectureId: 999999, studentId: 999999),
        ),
        throwsA(isA<PermissionException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('rejects invalid IDs and status before inserting', () async {
      final service = fixture.serviceFor(UserRole.admin);

      for (final attendance in [
        fixture.draft(lectureId: 0),
        fixture.draft(studentId: -1),
        fixture.draft(status: 'unknown'),
      ]) {
        await expectLater(
          service.createAttendance(attendance),
          throwsA(isA<ValidationException>()),
        );
      }
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('rejects attendance for cancelled lectures', () async {
      final raw = await fixture.db.database;
      await raw.update(
        'lectures',
        {'status': 'cancelled'},
        where: 'id = ?',
        whereArgs: [fixture.firstLectureId],
      );
      await expectLater(
        fixture.serviceFor(UserRole.admin).createAttendance(fixture.draft()),
        throwsA(isA<ValidationException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test(
      'records the authenticated user instead of caller-supplied actor',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final id = await service.createAttendance(
          fixture.draft(recordedBy: fixture.secondInstructorUserId),
        );
        final stored = await fixture.storedAttendance(id);
        expect(stored!.recordedBy, fixture.roleUserIds[UserRole.admin]);
      },
    );

    test(
      'translates duplicate attendance into a safe conflict error',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final originalId = await service.createAttendance(fixture.draft());

        await expectLater(
          service.createAttendance(fixture.draft()),
          throwsA(
            isA<ConflictException>().having(
              (error) => error.message,
              'message',
              'القيمة موجودة مسبقاً',
            ),
          ),
        );
        expect(await fixture.attendanceRows(), hasLength(1));
        expect((await fixture.storedAttendance(originalId))!.id, originalId);
      },
    );

    test(
      'replaces an invalid caller-supplied actor with the signed-in user',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final id = await service.createAttendance(
          fixture.draft(recordedBy: 999999),
        );
        expect(
          (await fixture.storedAttendance(id))!.recordedBy,
          fixture.roleUserIds[UserRole.admin],
        );
      },
    );
  });

  group('Attendance read', () {
    test(
      'returns only active enrolled students for an authorized lecture',
      () async {
        final roster = await fixture
            .serviceFor(UserRole.instructor)
            .getEnrolledStudentsForLecture(fixture.firstLectureId);
        expect(
          roster.map((student) => student.id),
          unorderedEquals(fixture.firstSectionStudentIds),
        );
      },
    );

    test(
      'inactive students are hidden while active roster members remain',
      () async {
        final inactiveStudentId = fixture.firstSectionStudentIds.last;
        await (await fixture.db.database).update(
          'students',
          {'is_active': 0},
          where: 'id = ?',
          whereArgs: [inactiveStudentId],
        );

        final roster = await fixture
            .serviceFor(UserRole.admin)
            .getEnrolledStudentsForLecture(fixture.firstLectureId);
        expect(
          roster.map((student) => student.id),
          unorderedEquals(fixture.firstSectionStudentIds.take(3)),
        );
      },
    );

    test(
      'inactive historical records remain stored but leave the rate denominator',
      () async {
        final inactiveStudentId = fixture.firstSectionStudentIds.last;
        await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.firstSectionStudentIds.first,
          status: 'late',
        );
        final historicalId = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: inactiveStudentId,
          status: 'present',
        );
        await (await fixture.db.database).update(
          'students',
          {'is_active': 0},
          where: 'id = ?',
          whereArgs: [inactiveStudentId],
        );
        final service = fixture.serviceFor(UserRole.admin);

        final statistics = await service.getAttendanceStatistics(
          filter: AttendanceFilter(studentId: inactiveStudentId),
        );
        final history = await service.getAttendanceHistory(
          filter: AttendanceFilter(studentId: inactiveStudentId),
        );
        final activeStudentStatistics = await service.getAttendanceStatistics(
          filter: AttendanceFilter(
            studentId: fixture.firstSectionStudentIds.first,
          ),
        );

        expect(statistics.expectedSessions, 0);
        expect(statistics.total, 0);
        expect(history.map((record) => record.id), [historicalId]);
        expect(
          (await fixture.storedAttendance(historicalId))!.attendanceStatus,
          'present',
        );
        expect(activeStudentStatistics.expectedSessions, 3);
        expect(activeStudentStatistics.attendanceRate, closeTo(1 / 3, 0.001));
      },
    );

    test('batch save rejects a partial active roster', () async {
      final service = fixture.serviceFor(UserRole.admin);
      await expectLater(
        service.saveLectureAttendance([
          fixture.draft(studentId: fixture.firstSectionStudentIds.first),
        ]),
        throwsA(isA<ValidationException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test(
      'batch attendance saves atomically and updates on resubmission',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final initial = fixture.firstSectionStudentIds
            .map((studentId) => fixture.draft(studentId: studentId))
            .toList();
        await service.saveLectureAttendance(initial);
        final lectureAfterSave = await (await fixture.db.database).query(
          'lectures',
          where: 'id = ?',
          whereArgs: [fixture.firstLectureId],
        );
        expect(lectureAfterSave.single['status'], 'completed');
        await service.saveLectureAttendance(
          initial
              .map((record) => record.copyWith(attendanceStatus: 'late'))
              .toList(),
        );
        final records = await service.getAttendanceByLecture(
          fixture.firstLectureId,
        );
        expect(records, hasLength(fixture.firstSectionStudentIds.length));
        expect(
          records.every((record) => record.attendanceStatus == 'late'),
          isTrue,
        );
      },
    );

    test('filters history and calculates status totals and rate', () async {
      final service = fixture.serviceFor(UserRole.admin);
      await service.createAttendance(
        fixture.draft(status: 'present', recordedBy: null),
      );
      await service.createAttendance(
        fixture.draft(
          lectureId: fixture.secondLectureId,
          studentId: fixture.firstSectionStudentIds[1],
          status: 'late',
        ),
      );
      await fixture.insertAttendance(
        lectureId: fixture.otherInstructorLectureId,
        studentId: fixture.studentEnrolledInBothId,
        status: 'absent',
      );

      final filtered = await service.getAttendanceHistory(
        filter: AttendanceFilter(
          sectionId: fixture.firstSectionId,
          fromDate: fixture.lectureDate,
          toDate: fixture.lectureDate,
        ),
      );
      expect(filtered, hasLength(2));
      final statistics = await service.getAttendanceStatistics(
        filter: AttendanceFilter(sectionId: fixture.firstSectionId),
      );
      expect(statistics.total, 2);
      expect(statistics.expectedSessions, 8);
      expect(statistics.present, 1);
      expect(statistics.late, 1);
      expect(statistics.attendanceRate, 0.25);
    });

    test(
      'history subject filters combine with student and dates and reset',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final raw = await fixture.db.database;
        final subjectRows = await raw.query(
          'sections',
          columns: ['subject_id'],
          where: 'id = ?',
          whereArgs: [fixture.firstSectionId],
        );
        final firstSubjectId = subjectRows.single['subject_id'] as int;
        final secondSubjectRows = await raw.query(
          'sections',
          columns: ['subject_id'],
          where: 'id = ?',
          whereArgs: [fixture.secondSectionId],
        );
        final secondSubjectId = secondSubjectRows.single['subject_id'] as int;
        final studentId = fixture.studentEnrolledInBothId;
        await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: studentId,
          status: 'present',
        );
        await fixture.insertAttendance(
          lectureId: fixture.secondLectureId,
          studentId: studentId,
          status: 'late',
        );
        await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: studentId,
          status: 'absent',
        );

        final bySubject = await service.getAttendanceHistory(
          filter: AttendanceFilter(subjectId: firstSubjectId),
        );
        final combined = await service.getAttendanceHistory(
          filter: AttendanceFilter(
            subjectId: firstSubjectId,
            studentId: studentId,
            fromDate: fixture.lectureDate,
            toDate: fixture.lectureDate,
          ),
        );
        final reset = await service.getAttendanceHistory();

        expect(bySubject.map((record) => record.lectureId).toSet(), {
          fixture.firstLectureId,
          fixture.secondLectureId,
        });
        expect(combined, hasLength(2));
        expect(
          combined.every((record) => record.studentId == studentId),
          isTrue,
        );
        expect(
          (await service.getAttendanceHistory(
            filter: AttendanceFilter(subjectId: secondSubjectId),
          )).map((record) => record.lectureId),
          [fixture.otherInstructorLectureId],
        );
        expect(reset, hasLength(3));
      },
    );

    test(
      'instructor history and statistics are scoped to owned sections',
      () async {
        await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final service = fixture.serviceFor(UserRole.instructor);
        expect(await service.getAttendanceHistory(), hasLength(1));
        expect((await service.getAttendanceStatistics()).total, 1);
      },
    );

    test(
      'student detail attendance history is scoped for instructors',
      () async {
        await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final session = SessionContext()
          ..start(
            User(
              id: fixture.roleUserIds[UserRole.instructor]!,
              username: 'instructor',
              passwordHash: 'hash',
              fullName: 'Instructor',
              role: UserRole.instructor,
            ),
            instructorId: fixture.firstInstructorId,
          );
        final service = StudentService(
          studentDao: fixture.studentDao,
          db: fixture.db,
          session: session,
        );
        final history = await service.listStudentAttendance(
          fixture.studentEnrolledInBothId,
        );
        expect(history, hasLength(1));
        expect(history.single.subjectName, 'Attendance First Section');
      },
    );

    test('rejects invalid history filters', () async {
      final service = fixture.serviceFor(UserRole.admin);
      await expectLater(
        service.getAttendanceHistory(
          filter: const AttendanceFilter(status: 'unknown'),
        ),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        service.getAttendanceStatistics(
          filter: const AttendanceFilter(
            fromDate: '2026-12-31',
            toDate: '2026-01-01',
          ),
        ),
        throwsA(isA<ValidationException>()),
      );
    });
    test('reads an existing ID and returns null for a missing ID', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
      );
      final service = fixture.serviceFor(UserRole.admin);

      final result = await service.getAttendanceById(id);
      expect(result, isNotNull);
      expect(result!.id, id);
      expect(result.lectureId, fixture.firstLectureId);

      expect(await service.getAttendanceById(999999), isNull);
    });

    test('reads only attendance belonging to the requested lecture', () async {
      final firstId = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
      );
      await fixture.insertAttendance(
        lectureId: fixture.otherInstructorLectureId,
        studentId: fixture.studentEnrolledInBothId,
      );
      await fixture.insertAttendance(
        lectureId: fixture.secondLectureId,
        studentId: fixture.firstSectionStudentIds[1],
      );

      final records = await fixture
          .serviceFor(UserRole.admin)
          .getAttendanceByLecture(fixture.firstLectureId);
      expect(records.map((record) => record.id), [firstId]);
    });

    test(
      'reads all attendance records for a student for global roles',
      () async {
        final firstId = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final secondId = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );

        final records = await fixture
            .serviceFor(UserRole.admin)
            .getAttendanceByStudent(fixture.studentEnrolledInBothId);
        expect(
          records.map((record) => record.id),
          unorderedEquals([firstId, secondId]),
        );
      },
    );

    test('rejects reading attendance for a nonexistent student', () async {
      await expectLater(
        fixture.serviceFor(UserRole.admin).getAttendanceByStudent(999999),
        throwsA(isA<NotFoundException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('instructor can read records in their own section', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
      );
      final service = fixture.serviceFor(UserRole.instructor);

      expect((await service.getAttendanceById(id))!.id, id);
      expect(
        (await service.getAttendanceByLecture(
          fixture.firstLectureId,
        )).map((record) => record.id),
        [id],
      );
    });

    test(
      'instructor cannot read another instructor section by lecture or ID',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final service = fixture.serviceFor(UserRole.instructor);

        await expectLater(
          service.getAttendanceByLecture(fixture.otherInstructorLectureId),
          throwsA(isA<PermissionException>()),
        );
        await expectLater(
          service.getAttendanceById(id),
          throwsA(isA<PermissionException>()),
        );
      },
    );

    test(
      'instructor student history is filtered to owned sections in SQL',
      () async {
        final ownId = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final otherId = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );

        final records = await fixture
            .serviceFor(UserRole.instructor)
            .getAttendanceByStudent(fixture.studentEnrolledInBothId);
        expect(records.map((record) => record.id), [ownId]);
        expect(records.map((record) => record.id), isNot(contains(otherId)));
      },
    );

    test(
      'admin, registrar, and supervisor retain global read access',
      () async {
        final firstId = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final otherId = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );

        for (final role in [
          UserRole.admin,
          UserRole.registrar,
          UserRole.supervisor,
        ]) {
          final service = fixture.serviceFor(role);
          expect(
            (await service.getAttendanceByLecture(
              fixture.otherInstructorLectureId,
            )).map((record) => record.id),
            [otherId],
          );
          expect(
            (await service.getAttendanceByStudent(
              fixture.studentEnrolledInBothId,
            )).map((record) => record.id),
            unorderedEquals([firstId, otherId]),
          );
        }
      },
    );

    test('rejects invalid IDs for all read operations', () async {
      final service = fixture.serviceFor(UserRole.admin);

      await expectLater(
        service.getAttendanceById(0),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        service.getAttendanceByLecture(-1),
        throwsA(isA<ValidationException>()),
      );
      await expectLater(
        service.getAttendanceByStudent(0),
        throwsA(isA<ValidationException>()),
      );
    });

    test(
      'permission check rejects a logged-out read before ID validation',
      () async {
        final service = fixture.serviceWithSession(SessionContext());

        await expectLater(
          service.getAttendanceById(0),
          throwsA(isA<PermissionException>()),
        );
        await expectLater(
          service.getAttendanceByLecture(999999),
          throwsA(isA<PermissionException>()),
        );
      },
    );
  });

  group('Attendance update', () {
    test('updates status, notes, and both fields in SQLite', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
        notes: 'Initial note',
      );
      final service = fixture.serviceFor(UserRole.admin);
      var stored = (await fixture.storedAttendance(id))!;

      await service.updateAttendance(stored.copyWith(attendanceStatus: 'late'));
      stored = (await fixture.storedAttendance(id))!;
      expect(stored.attendanceStatus, 'late');
      expect(stored.notes, 'Initial note');

      await service.updateAttendance(stored.copyWith(notes: 'Updated note'));
      stored = (await fixture.storedAttendance(id))!;
      expect(stored.attendanceStatus, 'late');
      expect(stored.notes, 'Updated note');

      await service.updateAttendance(
        stored.copyWith(attendanceStatus: 'excused', notes: 'Final note'),
      );
      stored = (await fixture.storedAttendance(id))!;
      expect(stored.attendanceStatus, 'excused');
      expect(stored.notes, 'Final note');
    });

    test('rejects updating a nonexistent record', () async {
      final service = fixture.serviceFor(UserRole.admin);

      await expectLater(
        service.updateAttendance(fixture.draft(id: 999999)),
        throwsA(isA<NotFoundException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('rejects invalid status and IDs without changing the row', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
        notes: 'Keep unchanged',
      );
      final service = fixture.serviceFor(UserRole.admin);
      final original = (await fixture.storedAttendance(id))!;
      final invalidUpdates = [
        original.copyWith(attendanceStatus: 'unknown'),
        original.copyWith(id: 0),
        original.copyWith(id: null),
        original.copyWith(lectureId: 0),
        original.copyWith(studentId: -1),
      ];

      for (final update in invalidUpdates) {
        await expectLater(
          service.updateAttendance(update),
          throwsA(isA<ValidationException>()),
        );
      }
      final stored = (await fixture.storedAttendance(id))!;
      expect(stored.lectureId, original.lectureId);
      expect(stored.studentId, original.studentId);
      expect(stored.attendanceStatus, original.attendanceStatus);
      expect(stored.notes, original.notes);
    });

    test(
      'does not edit attendance for a student who is now inactive',
      () async {
        final studentId = fixture.firstSectionStudentIds.last;
        final id = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: studentId,
          status: 'present',
        );
        await (await fixture.db.database).update(
          'students',
          {'is_active': 0},
          where: 'id = ?',
          whereArgs: [studentId],
        );
        final service = fixture.serviceFor(UserRole.admin);

        await service.updateAttendance(
          (await fixture.storedAttendance(
            id,
          ))!.copyWith(notes: 'Historical note correction'),
        );

        await expectLater(
          service.updateAttendance(
            (await fixture.storedAttendance(
              id,
            ))!.copyWith(attendanceStatus: 'late'),
          ),
          throwsA(isA<ValidationException>()),
        );
        expect(
          (await fixture.storedAttendance(id))!.attendanceStatus,
          'present',
        );
        expect(
          (await fixture.storedAttendance(id))!.notes,
          'Historical note correction',
        );
        expect(await fixture.attendanceRows(), hasLength(1));
      },
    );

    test(
      'instructor cannot update a record owned by another instructor',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
          notes: 'Original',
        );
        final service = fixture.serviceFor(UserRole.instructor);

        await expectLater(
          service.updateAttendance(fixture.draft(id: id, notes: 'Tampered')),
          throwsA(isA<PermissionException>()),
        );
        expect((await fixture.storedAttendance(id))!.notes, 'Original');
        expect(await fixture.attendanceRows(), hasLength(1));
      },
    );

    test(
      'instructor cannot move a foreign record into their own section',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final service = fixture.serviceFor(UserRole.instructor);

        await expectLater(
          service.updateAttendance(
            fixture.draft(id: id, lectureId: fixture.firstLectureId),
          ),
          throwsA(isA<PermissionException>()),
        );
        expect(
          (await fixture.storedAttendance(id))!.lectureId,
          fixture.otherInstructorLectureId,
        );
      },
    );

    test(
      'instructor cannot move their own record to another section',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );
        final service = fixture.serviceFor(UserRole.instructor);

        await expectLater(
          service.updateAttendance(
            fixture.draft(id: id, lectureId: fixture.otherInstructorLectureId),
          ),
          throwsA(isA<PermissionException>()),
        );
        expect(
          (await fixture.storedAttendance(id))!.lectureId,
          fixture.firstLectureId,
        );
      },
    );

    test(
      'rejects missing or withdrawn target enrollment without mutation',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
          notes: 'Unchanged',
        );
        final service = fixture.serviceFor(UserRole.admin);
        final original = (await fixture.storedAttendance(id))!;

        for (final studentId in [
          fixture.studentWithoutEnrollmentId,
          fixture.studentWithWithdrawnEnrollmentId,
        ]) {
          await expectLater(
            service.updateAttendance(original.copyWith(studentId: studentId)),
            throwsA(isA<ValidationException>()),
          );
          final stored = (await fixture.storedAttendance(id))!;
          expect(stored.studentId, original.studentId);
          expect(stored.notes, original.notes);
        }
        expect(await fixture.attendanceRows(), hasLength(1));
      },
    );

    test(
      'rejects moving a record to a section without student enrollment',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.firstLectureId,
          studentId: fixture.studentEnrolledInBothId,
          notes: 'Unchanged',
        );
        final service = fixture.serviceFor(UserRole.admin);
        final original = (await fixture.storedAttendance(id))!;

        await expectLater(
          service.updateAttendance(
            original.copyWith(
              lectureId: fixture.otherInstructorLectureId,
              studentId: fixture.firstSectionStudentIds[1],
            ),
          ),
          throwsA(isA<ValidationException>()),
        );
        final stored = (await fixture.storedAttendance(id))!;
        expect(stored.lectureId, original.lectureId);
        expect(stored.studentId, original.studentId);
        expect(stored.notes, original.notes);
        expect(await fixture.attendanceRows(), hasLength(1));
      },
    );

    test('registrar cannot update attendance', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
        notes: 'Original',
      );
      final service = fixture.serviceFor(UserRole.registrar);

      await expectLater(
        service.updateAttendance(fixture.draft(id: id, notes: 'Changed')),
        throwsA(isA<PermissionException>()),
      );
      expect((await fixture.storedAttendance(id))!.notes, 'Original');
    });
  });

  group('Attendance delete', () {
    test('deletes an authorized record from SQLite', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
      );

      await fixture.serviceFor(UserRole.admin).deleteAttendance(id);

      expect(await fixture.storedAttendance(id), isNull);
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test('returns NotFoundException for a nonexistent ID', () async {
      final service = fixture.serviceFor(UserRole.admin);

      await expectLater(
        service.deleteAttendance(999999),
        throwsA(isA<NotFoundException>()),
      );
      expect(await fixture.attendanceRows(), isEmpty);
    });

    test(
      'instructor cannot delete another instructor section record',
      () async {
        final id = await fixture.insertAttendance(
          lectureId: fixture.otherInstructorLectureId,
          studentId: fixture.studentEnrolledInBothId,
        );

        await expectLater(
          fixture.serviceFor(UserRole.instructor).deleteAttendance(id),
          throwsA(isA<PermissionException>()),
        );
        expect(await fixture.storedAttendance(id), isNotNull);
        expect(await fixture.attendanceRows(), hasLength(1));
      },
    );

    test('supervisor cannot delete attendance', () async {
      final id = await fixture.insertAttendance(
        lectureId: fixture.firstLectureId,
        studentId: fixture.studentEnrolledInBothId,
      );

      await expectLater(
        fixture.serviceFor(UserRole.supervisor).deleteAttendance(id),
        throwsA(isA<PermissionException>()),
      );
      expect(await fixture.storedAttendance(id), isNotNull);
    });
  });

  group('Attendance role permissions', () {
    test(
      'admin can perform global CRUD in another instructor section',
      () async {
        final service = fixture.serviceFor(UserRole.admin);
        final id = await service.createAttendance(
          fixture.draft(lectureId: fixture.otherInstructorLectureId),
        );
        expect(
          (await service.getAttendanceById(id))!.lectureId,
          fixture.otherInstructorLectureId,
        );

        await service.updateAttendance(
          fixture.draft(
            id: id,
            lectureId: fixture.otherInstructorLectureId,
            status: 'late',
            notes: 'Admin update',
          ),
        );
        expect((await fixture.storedAttendance(id))!.notes, 'Admin update');

        await service.deleteAttendance(id);
        expect(await fixture.storedAttendance(id), isNull);
      },
    );

    test('instructor can perform CRUD within their own section', () async {
      final service = fixture.serviceFor(UserRole.instructor);
      final id = await service.createAttendance(
        fixture.draft(studentId: fixture.firstSectionStudentIds[1]),
      );

      expect((await service.getAttendanceById(id))!.id, id);
      await service.updateAttendance(
        fixture.draft(
          id: id,
          studentId: fixture.firstSectionStudentIds[1],
          status: 'late',
        ),
      );
      expect((await fixture.storedAttendance(id))!.attendanceStatus, 'late');

      await service.deleteAttendance(id);
      expect(await fixture.storedAttendance(id), isNull);
    });
  });
}
