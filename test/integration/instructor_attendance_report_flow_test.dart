import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/attendance_report.dart';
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
    'instructor records a full roster and reads persisted reports',
    () async {
      await context.createAdmin();
      await context.login();
      final instructor = await context.instructors.createInstructor(
        fullName: 'د. عمر خالد',
        username: 'qa_instructor',
        password: testPassword,
        confirmPassword: testPassword,
        employeeNumber: 'QA-INS-2',
        specialization: 'التدريب الرياضي',
      );
      final supervisor = await context.users.createUser(
        fullName: 'مشرف الاختبار',
        username: 'qa_supervisor',
        password: testPassword,
        confirmPassword: testPassword,
        role: UserRole.supervisor,
      );
      final student = await context.students.createStudent(
        studentNumber: 'QA3001',
        fullName: 'سارة ناصر',
      );
      final subject = await context.subjects.createSubject(
        subjectCode: 'QA-301',
        subjectName: 'التدريب الرياضي / Sports Training',
        creditHours: 2,
      );
      final section = await context.sections.createSection(
        subjectId: subject.id!,
        instructorId: instructor.id,
        sectionNumber: '01',
        semester: 'الثاني',
        academicYear: testAcademicYear(),
      );
      await context.enrollments.enrollStudent(
        studentId: student.id!,
        sectionId: section.id!,
      );

      context.auth.logout();
      await context.auth.login(instructor.username, testPassword);
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final lecture = await context.lectures.createLecture(
        sectionId: section.id!,
        lectureDate: DateTime(
          yesterday.year,
          yesterday.month,
          yesterday.day,
        ).toIso8601String().substring(0, 10),
        startTime: '09:00',
        endTime: '10:00',
        topic: 'تدريب الفريق الساعة 10 / Team practice',
      );
      expect(
        (await context.lectures.assertAttendanceAllowed(lecture.id!)).id,
        lecture.id,
      );
      final roster = await context.attendance.getEnrolledStudentsForLecture(
        lecture.id!,
      );
      expect(roster.map((item) => item.id), contains(student.id));

      await context.attendance.saveLectureAttendance([
        Attendance(
          lectureId: lecture.id!,
          studentId: student.id!,
          attendanceStatus: 'late',
          notes: 'وصل متأخراً / Arrived late',
        ),
      ]);
      final records = await context.attendance.getAttendanceByLecture(
        lecture.id!,
      );
      expect(records, hasLength(1));
      expect(records.single.notes, 'وصل متأخراً / Arrived late');
      expect(records.single.attendanceStatus, 'late');

      final report = await context.reports.getAttendanceReport(
        group: AttendanceReportGroup.student,
        filter: AttendanceReportFilter(studentId: student.id),
      );
      expect(report.totalRecords, 1);
      expect(report.totalExpectedSessions, 1);
      expect(report.late, 1);
      expect((await context.dashboard.loadDashboard()).attendance, isNotNull);

      context.auth.logout();
      await context.auth.login(supervisor.username, testPassword);
      expect(
        context.attendance.createAttendance(
          Attendance(
            lectureId: lecture.id!,
            studentId: student.id!,
            attendanceStatus: 'present',
          ),
        ),
        throwsA(isA<PermissionException>()),
      );
      expect(
        (await context.attendance.getAttendanceByLecture(
          lecture.id!,
        )).single.id,
        records.single.id,
      );
    },
  );
}
