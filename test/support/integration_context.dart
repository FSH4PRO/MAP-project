import 'package:final_project/database/attendance_dao.dart';
import 'package:final_project/database/dashboard_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/enrollment_dao.dart';
import 'package:final_project/database/instructor_dao.dart';
import 'package:final_project/database/lecture_dao.dart';
import 'package:final_project/database/report_dao.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/database/subject_dao.dart';
import 'package:final_project/database/user_dao.dart';
import 'package:final_project/services/attendance_service.dart';
import 'package:final_project/services/auth_service.dart';
import 'package:final_project/services/dashboard_service.dart';
import 'package:final_project/services/enrollment_service.dart';
import 'package:final_project/services/instructor_service.dart';
import 'package:final_project/services/lecture_service.dart';
import 'package:final_project/services/report_service.dart';
import 'package:final_project/services/section_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/services/student_service.dart';
import 'package:final_project/services/subject_service.dart';
import 'package:final_project/services/user_service.dart';

class IntegrationContext {
  IntegrationContext() {
    userDao = UserDao(database);
    instructorDao = InstructorDao(database);
    studentDao = StudentDao(database);
    subjectDao = SubjectDao(database);
    sectionDao = SectionDao(database);
    enrollmentDao = EnrollmentDao(database);
    lectureDao = LectureDao(database);
    attendanceDao = AttendanceDao(database);
    reportDao = ReportDao(database);
    dashboardDao = DashboardDao(database);

    auth = AuthService(
      userDao: userDao,
      instructorDao: instructorDao,
      db: database,
      session: session,
    );
    users = UserService(userDao: userDao, db: database, session: session);
    instructors = InstructorService(
      userDao: userDao,
      instructorDao: instructorDao,
      db: database,
      session: session,
    );
    students = StudentService(
      studentDao: studentDao,
      db: database,
      session: session,
    );
    subjects = SubjectService(
      subjectDao: subjectDao,
      db: database,
      session: session,
    );
    sections = SectionService(
      sectionDao: sectionDao,
      subjectDao: subjectDao,
      instructorDao: instructorDao,
      db: database,
      session: session,
    );
    enrollments = EnrollmentService(
      enrollmentDao: enrollmentDao,
      studentDao: studentDao,
      sectionDao: sectionDao,
      db: database,
      session: session,
    );
    lectures = LectureService(
      lectureDao: lectureDao,
      sectionDao: sectionDao,
      db: database,
      session: session,
    );
    attendance = AttendanceService(
      attendanceDao: attendanceDao,
      studentDao: studentDao,
      db: database,
      session: session,
    );
    reports = ReportService(reportDao: reportDao, session: session);
    dashboard = DashboardService(
      dashboardDao: dashboardDao,
      reportService: reports,
      session: session,
    );
  }

  final database = DatabaseHelper.forTesting();
  final session = SessionContext();

  late final UserDao userDao;
  late final InstructorDao instructorDao;
  late final StudentDao studentDao;
  late final SubjectDao subjectDao;
  late final SectionDao sectionDao;
  late final EnrollmentDao enrollmentDao;
  late final LectureDao lectureDao;
  late final AttendanceDao attendanceDao;
  late final ReportDao reportDao;
  late final DashboardDao dashboardDao;
  late final AuthService auth;
  late final UserService users;
  late final InstructorService instructors;
  late final StudentService students;
  late final SubjectService subjects;
  late final SectionService sections;
  late final EnrollmentService enrollments;
  late final LectureService lectures;
  late final AttendanceService attendance;
  late final ReportService reports;
  late final DashboardService dashboard;

  Future<void> open() async {
    await database.database;
  }

  Future<void> createAdmin() async {
    await auth.createFirstAdmin(
      fullName: 'مدير الاختبار',
      username: 'qa_admin',
      password: testPassword,
      confirmPassword: testPassword,
    );
  }

  Future<void> login({
    String username = 'qa_admin',
    String password = testPassword,
  }) async {
    await auth.login(username, password);
  }

  Future<void> dispose() => database.close();
}

String testAcademicYear() {
  final year = DateTime.now().year;
  return '$year-${year + 1}';
}

const testPassword = 'StrongPass1';
