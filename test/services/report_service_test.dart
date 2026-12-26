import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/report_dao.dart';
import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/attendance_report.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/report_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper db;
  late ReportService reports;
  late int sectionId;
  late int lectureOne;
  late int lectureTwo;
  late int lectureThree;
  late int cancelledLecture;
  late int subjectId;
  late int secondSubjectId;
  late int secondSectionId;
  late int studentOne;
  late int studentTwo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = DatabaseHelper.forTesting();
    final raw = await db.database;
    final userId = await raw.insert('users', {
      'username': 'report-admin',
      'password_hash': 'hash',
      'full_name': 'Report Admin',
      'user_type': 'admin',
    });
    final instructorUserId = await raw.insert('users', {
      'username': 'report-instructor',
      'password_hash': 'hash',
      'full_name': 'Report Instructor',
      'user_type': 'instructor',
    });
    final instructorId = await raw.insert('instructors', {
      'user_id': instructorUserId,
    });
    subjectId = await raw.insert('subjects', {
      'subject_code': 'RPT101',
      'subject_name': 'Reporting',
    });
    sectionId = await raw.insert('sections', {
      'subject_id': subjectId,
      'instructor_id': instructorId,
      'section_number': '01',
      'semester': 'Fall',
      'academic_year': '2026-2027',
    });
    secondSubjectId = await raw.insert('subjects', {
      'subject_code': 'RPT102',
      'subject_name': 'Reporting Two',
    });
    secondSectionId = await raw.insert('sections', {
      'subject_id': secondSubjectId,
      'instructor_id': instructorId,
      'section_number': '02',
      'semester': 'Fall',
      'academic_year': '2026-2027',
    });
    Future<int> lecture(
      String date, {
      int? forSection,
      String status = 'scheduled',
    }) =>
        raw.insert('lectures', {
          'section_id': forSection ?? sectionId,
          'lecture_date': date,
          'start_time': '09:00',
          'end_time': '10:00',
          'status': status,
        });

    lectureOne = await lecture('2026-09-01');
    lectureTwo = await lecture('2026-09-08');
    cancelledLecture = await lecture('2026-09-15', status: 'cancelled');
    lectureThree = await lecture('2026-09-01', forSection: secondSectionId);
    studentOne = await raw.insert('students', {
      'student_number': 'RPT-1',
      'full_name': 'Student One',
    });
    studentTwo = await raw.insert('students', {
      'student_number': 'RPT-2',
      'full_name': 'Student Two',
    });
    for (final studentId in [studentOne, studentTwo]) {
      await raw.insert('enrollments', {
        'student_id': studentId,
        'section_id': sectionId,
        'status': 'active',
      });
    }
    Future<void> attendance(int lectureId, int studentId, String status) async {
      await raw.insert('attendance', {
        'lecture_id': lectureId,
        'student_id': studentId,
        'attendance_status': status,
      });
    }

    await attendance(lectureOne, studentOne, 'present');
    await attendance(lectureOne, studentTwo, 'late');
    await attendance(lectureTwo, studentOne, 'absent');
    // Historical records on cancelled lectures remain stored, but are omitted
    // from report counts and denominators.
    await attendance(cancelledLecture, studentTwo, 'present');

    final session = SessionContext()
      ..start(
        User(
          id: userId,
          username: 'report-admin',
          passwordHash: 'hash',
          fullName: 'Report Admin',
          role: UserRole.admin,
        ),
      );
    reports = ReportService(reportDao: ReportDao(db), session: session);
  });

  tearDown(() => db.close());

  Future<int> addStudent(String name, String number, int forSection) async {
    final raw = await db.database;
    final id = await raw.insert('students', {
      'student_number': number,
      'full_name': name,
    });
    await raw.insert('enrollments', {
      'student_id': id,
      'section_id': forSection,
      'status': 'active',
    });
    return id;
  }

  Future<void> addAttendance(int lectureId, int studentId, String status) async {
    final raw = await db.database;
    await raw.insert('attendance', {
      'lecture_id': lectureId,
      'student_id': studentId,
      'attendance_status': status,
    });
  }

  test('overall denominators exclude cancelled sessions', () async {
    final report = await reports.getAttendanceReport(
      group: AttendanceReportGroup.overall,
    );
    expect(report.rows, hasLength(1));
    expect(report.totalExpectedSessions, 4); // 2 active students × 2 lectures
    expect(report.totalRecords, 3);
    expect(report.present, 1);
    expect(report.absent, 1);
    expect(report.late, 1);
    expect(report.attendancePercentage, 50);
    expect(report.absencePercentage, 25);
  });

  test(
    'student rows calculate percentages against each student expected sessions',
    () async {
      final report = await reports.getAttendanceReport(
        group: AttendanceReportGroup.student,
      );
      final row = report.rows.singleWhere((value) => value.id == studentOne);
      expect(row.expectedSessions, 2);
      expect(row.totalRecords, 2);
      expect(row.attendancePercentage, 50);
      expect(row.absencePercentage, 50);
    },
  );

  test('student rows rank absences first and include zero-absence students', () async {
    final alphaStudent = await addStudent(
      'Alpha Student',
      'RPT-3',
      sectionId,
    );

    final report = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
    );

    expect(report.rows.map((row) => row.id), [
      studentOne,
      alphaStudent,
      studentTwo,
    ]);
    expect(report.rows.map((row) => row.absent), [1, 0, 0]);
  });

  test('equal absence counts use student name then student ID ordering', () async {
    final firstSameName = await addStudent('Same Name', 'RPT-3', sectionId);
    final secondSameName = await addStudent('Same Name', 'RPT-4', sectionId);

    final report = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
    );
    final sameNameIds = report.rows
        .where((row) => row.label == 'Same Name')
        .map((row) => row.id)
        .toList();

    expect(sameNameIds, [firstSameName, secondSameName]);
  });

  test('student absence counts ignore the generic status filter', () async {
    final allStatuses = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
    );
    final presentOnly = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: const AttendanceReportFilter(status: 'present'),
    );

    expect(
      presentOnly.rows.map((row) => (row.id, row.absent)),
      allStatuses.rows.map((row) => (row.id, row.absent)),
    );
    expect(
      presentOnly.rows.singleWhere((row) => row.id == studentOne).absent,
      1,
    );
    // The generic status filter still constrains non-student groupings.
    final subjectReport = await reports.getAttendanceReport(
      group: AttendanceReportGroup.subject,
      filter: const AttendanceReportFilter(status: 'present'),
    );
    expect(subjectReport.absent, 0);
  });

  test('student ranking preserves date, subject, section, and student filters', () async {
    final secondSectionStudent = await addStudent(
      'Scoped Student',
      'RPT-3',
      secondSectionId,
    );
    await addAttendance(lectureThree, secondSectionStudent, 'absent');

    final bySubject = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: AttendanceReportFilter(subjectId: secondSubjectId),
    );
    expect(bySubject.rows.map((row) => row.id), [secondSectionStudent]);

    final bySection = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: AttendanceReportFilter(sectionId: secondSectionId),
    );
    expect(bySection.rows.map((row) => row.id), [secondSectionStudent]);

    final byDate = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: const AttendanceReportFilter(
        fromDate: '2026-09-08',
        toDate: '2026-09-08',
      ),
    );
    expect(byDate.rows.map((row) => row.id).toSet(), {studentOne, studentTwo});

    final byStudent = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: AttendanceReportFilter(studentId: studentOne),
    );
    expect(byStudent.rows.map((row) => row.id), [studentOne]);

    final combined = await reports.getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: AttendanceReportFilter(
        fromDate: '2026-09-01',
        toDate: '2026-09-01',
        subjectId: secondSubjectId,
        sectionId: secondSectionId,
        studentId: secondSectionStudent,
      ),
    );
    expect(combined.rows, hasLength(1));
    expect(combined.rows.single.id, secondSectionStudent);
    expect(combined.rows.single.expectedSessions, 1);
    expect(combined.rows.single.absent, 1);
  });

  test('non-student groupings remain alphabetically ordered', () async {
    final secondSectionStudent = await addStudent(
      'Scoped Student',
      'RPT-3',
      secondSectionId,
    );
    await addAttendance(lectureThree, secondSectionStudent, 'absent');

    final report = await reports.getAttendanceReport(
      group: AttendanceReportGroup.subject,
    );

    expect(report.rows.map((row) => row.id), [subjectId, secondSubjectId]);
  });

  test(
    'section, subject, and instructor groupings query database records',
    () async {
      for (final group in [
        AttendanceReportGroup.section,
        AttendanceReportGroup.subject,
        AttendanceReportGroup.instructor,
      ]) {
        final report = await reports.getAttendanceReport(group: group);
        expect(report.rows, hasLength(1), reason: 'group: $group');
        expect(
          report.rows.single.expectedSessions,
          4,
          reason: 'group: $group',
        );
        expect(report.rows.single.totalRecords, 3, reason: 'group: $group');
        expect(report.rows.single.present, 1, reason: 'group: $group');
        expect(report.rows.single.absent, 1, reason: 'group: $group');
        expect(report.rows.single.late, 1, reason: 'group: $group');
      }
    },
  );

  test(
    'date, section, and status filters apply to actual rows and scope',
    () async {
      final report = await reports.getAttendanceReport(
        group: AttendanceReportGroup.lecture,
        filter: AttendanceReportFilter(
          sectionId: sectionId,
          fromDate: '2026-09-01',
          toDate: '2026-09-01',
          status: 'late',
        ),
      );
      expect(report.rows, hasLength(1));
      expect(report.rows.single.id, lectureOne);
      expect(report.totalExpectedSessions, 2);
      expect(report.totalRecords, 1);
      expect(report.late, 1);
      expect(report.attendancePercentage, 50);
    },
  );

  test('empty data returns zero summaries without division by zero', () async {
    final emptyDb = DatabaseHelper.forTesting();
    final session = SessionContext()
      ..start(
        const User(
          username: 'empty-admin',
          passwordHash: 'hash',
          fullName: 'Empty Admin',
          role: UserRole.admin,
        ),
      );
    final emptyReports = ReportService(
      reportDao: ReportDao(emptyDb),
      session: session,
    );
    final report = await emptyReports.getAttendanceReport(
      group: AttendanceReportGroup.overall,
    );
    expect(report.rows, isEmpty);
    expect(report.attendancePercentage, 0);
    expect(report.absencePercentage, 0);
    await emptyDb.close();
  });

  test('invalid date ranges are rejected', () async {
    await expectLater(
      reports.getAttendanceReport(
        group: AttendanceReportGroup.overall,
        filter: const AttendanceReportFilter(
          fromDate: '2026-09-30',
          toDate: '2026-09-01',
        ),
      ),
      throwsA(isA<ValidationException>()),
    );
  });
}
