import 'package:final_project/database/dashboard_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/report_dao.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/services/dashboard_service.dart';
import 'package:final_project/services/report_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

void main() {
  late DatabaseHelper db;
  late int adminUserId;
  late int firstInstructorId;
  late int secondInstructorId;
  late int firstSectionId;
  late int firstLectureId;
  late int cancelledLectureId;
  late int secondLectureId;
  late int firstStudentId;
  late String pastLectureDate;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = DatabaseHelper.forTesting();
    final raw = await db.database;
    pastLectureDate = _dateOnly(
      DateTime.now().toLocal().subtract(const Duration(days: 2)),
    );
    Future<int> addUser(String name, UserRole role) => raw.insert('users', {
      'username': name.toLowerCase().replaceAll(' ', '-'),
      'password_hash': 'hash',
      'full_name': name,
      'user_type': role.dbValue,
    });

    adminUserId = await addUser('Dashboard Admin', UserRole.admin);
    final firstInstructorUser = await addUser(
      'Instructor One',
      UserRole.instructor,
    );
    final secondInstructorUser = await addUser(
      'Instructor Two',
      UserRole.instructor,
    );
    firstInstructorId = await raw.insert('instructors', {
      'user_id': firstInstructorUser,
    });
    secondInstructorId = await raw.insert('instructors', {
      'user_id': secondInstructorUser,
    });
    final firstSubject = await raw.insert('subjects', {
      'subject_code': 'DB-1',
      'subject_name': 'Database One',
    });
    final secondSubject = await raw.insert('subjects', {
      'subject_code': 'DB-2',
      'subject_name': 'Database Two',
    });
    firstSectionId = await raw.insert('sections', {
      'subject_id': firstSubject,
      'instructor_id': firstInstructorId,
      'section_number': '01',
      'semester': 'Fall',
      'academic_year': '2026-2027',
    });
    final secondSection = await raw.insert('sections', {
      'subject_id': secondSubject,
      'instructor_id': secondInstructorId,
      'section_number': '02',
      'semester': 'Fall',
      'academic_year': '2026-2027',
    });
    Future<int> addLecture(
      int sectionId,
      String date, {
      String status = 'completed',
    }) => raw.insert('lectures', {
      'section_id': sectionId,
      'lecture_date': date,
      'start_time': '09:00',
      'end_time': '10:00',
      'status': status,
    });

    firstLectureId = await addLecture(firstSectionId, pastLectureDate);
    cancelledLectureId = await addLecture(
      firstSectionId,
      pastLectureDate,
      status: 'cancelled',
    );
    secondLectureId = await addLecture(secondSection, pastLectureDate);
    final firstStudent = await raw.insert('students', {
      'student_number': 'D-1',
      'full_name': 'Dashboard Student One',
    });
    final secondStudent = await raw.insert('students', {
      'student_number': 'D-2',
      'full_name': 'Dashboard Student Two',
    });
    firstStudentId = firstStudent;
    await raw.insert('enrollments', {
      'student_id': firstStudent,
      'section_id': firstSectionId,
    });
    await raw.insert('enrollments', {
      'student_id': secondStudent,
      'section_id': secondSection,
    });
    Future<void> addAttendance(
      int lectureId,
      int studentId,
      String status,
    ) async {
      await raw.insert('attendance', {
        'lecture_id': lectureId,
        'student_id': studentId,
        'attendance_status': status,
      });
    }

    await addAttendance(firstLectureId, firstStudent, 'present');
    await addAttendance(secondLectureId, secondStudent, 'absent');
    await addAttendance(cancelledLectureId, firstStudent, 'late');
  });

  tearDown(() => db.close());

  DashboardService serviceFor(UserRole role, {int? instructorId}) {
    final id = role == UserRole.admin
        ? adminUserId
        : role == UserRole.instructor && instructorId == secondInstructorId
        ? 3
        : role == UserRole.instructor
        ? 2
        : 4;
    final session = SessionContext()
      ..start(
        User(
          id: id,
          username: 'dashboard-user',
          passwordHash: 'hash',
          fullName: 'Dashboard User',
          role: role,
        ),
        instructorId: role == UserRole.instructor ? instructorId : null,
      );
    final reports = ReportService(reportDao: ReportDao(db), session: session);
    return DashboardService(
      dashboardDao: DashboardDao(db),
      reportService: reports,
      session: session,
    );
  }

  test('admin dashboard reads real entity and attendance totals', () async {
    final snapshot = await serviceFor(UserRole.admin).loadDashboard();
    expect(snapshot.totalStudents, 2);
    expect(snapshot.totalInstructors, 2);
    expect(snapshot.totalSubjects, 2);
    expect(snapshot.totalSections, 2);
    expect(snapshot.totalLectures, 3);
    expect(snapshot.totalEnrollments, 2);
    expect(snapshot.attendance!.totalRecords, 3);
    expect(snapshot.attendance!.present, 1);
    expect(snapshot.attendance!.absent, 1);
    expect(snapshot.attendance!.attendancePercentage, 50);
    expect(snapshot.recentAttendance, hasLength(2));
    expect(snapshot.trends.single.expectedSessions, 2);
    expect(snapshot.trends.single.attendedSessions, 1);
  });

  test('inactive students leave dashboard attendance denominators', () async {
    final raw = await db.database;
    await raw.update(
      'students',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [firstStudentId],
    );

    final snapshot = await serviceFor(UserRole.admin).loadDashboard();

    expect(snapshot.attendance!.expectedSessions, 1);
    expect(snapshot.attendance!.totalRecords, 3);
    expect(snapshot.attendance!.present, 0);
    expect(snapshot.attendance!.attendancePercentage, 0);
    expect(snapshot.trends.single.expectedSessions, 1);
    expect(snapshot.trends.single.attendedSessions, 0);
  });

  test('instructor dashboard scopes lecture and attendance data', () async {
    final snapshot = await serviceFor(
      UserRole.instructor,
      instructorId: firstInstructorId,
    ).loadDashboard();
    expect(snapshot.totalLectures, 2);
    expect(snapshot.totalSubjects, isNull);
    expect(snapshot.totalSections, isNull);
    expect(snapshot.totalEnrollments, isNull);
    expect(snapshot.attendance!.totalRecords, 2);
    expect(snapshot.attendance!.attendancePercentage, 100);
    expect(snapshot.recentAttendance, hasLength(1));
    final otherInstructor = await serviceFor(
      UserRole.instructor,
      instructorId: secondInstructorId,
    ).loadDashboard();
    expect(otherInstructor.attendance!.totalRecords, 1);
  });

  test(
    'dashboard includes past scheduled sessions without attendance',
    () async {
      final raw = await db.database;
      final futureDate = _dateOnly(
        DateTime.now().toLocal().add(const Duration(days: 2)),
      );
      final futureLecture = await raw.insert('lectures', {
        'section_id': firstSectionId,
        'lecture_date': futureDate,
        'start_time': '09:00',
        'end_time': '10:00',
        'status': 'completed',
      });
      await raw.insert('lectures', {
        'section_id': firstSectionId,
        'lecture_date': pastLectureDate,
        'start_time': '09:00',
        'end_time': '10:00',
        'status': 'scheduled',
      });
      await raw.insert('attendance', {
        'lecture_id': futureLecture,
        'student_id': firstStudentId,
        'attendance_status': 'present',
      });
      final snapshot = await serviceFor(UserRole.admin).loadDashboard();

      expect(snapshot.attendance!.expectedSessions, 3);
      expect(snapshot.attendance!.totalRecords, 4);
      expect(snapshot.attendance!.absent, 1);
      expect(
        snapshot.attendance!.attendancePercentage,
        closeTo(100 / 3, 0.001),
      );
      expect(snapshot.trends.single.expectedSessions, 3);
      expect(snapshot.trends.single.attendedSessions, 1);
      expect(snapshot.trends.single.percentage, closeTo(100 / 3, 0.001));
    },
  );

  test('supervisor sees only metrics allowed by the role matrix', () async {
    final snapshot = await serviceFor(UserRole.supervisor).loadDashboard();
    expect(snapshot.totalStudents, 2);
    expect(snapshot.totalInstructors, 2);
    expect(snapshot.totalSubjects, isNull);
    expect(snapshot.totalSections, isNull);
    expect(snapshot.totalEnrollments, isNull);
    expect(snapshot.attendance, isNotNull);
  });

  test('empty database gives zero counts and empty activity/trends', () async {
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
    final snapshot = await DashboardService(
      dashboardDao: DashboardDao(emptyDb),
      reportService: ReportService(
        reportDao: ReportDao(emptyDb),
        session: session,
      ),
      session: session,
    ).loadDashboard();
    expect(snapshot.totalStudents, 0);
    expect(snapshot.totalLectures, 0);
    expect(snapshot.attendance!.totalRecords, 0);
    expect(snapshot.attendance!.attendancePercentage, 0);
    expect(snapshot.recentLectures, isEmpty);
    expect(snapshot.recentAttendance, isEmpty);
    expect(snapshot.trends, isEmpty);
    await emptyDb.close();
  });
}
