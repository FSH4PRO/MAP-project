import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/student.dart';
import '../models/lecture.dart';
import '../screens/lectures/add_lecture_screen.dart';
import '../screens/lectures/lectures_list_screen.dart';
import '../screens/attendance/attendance_crud_screen.dart';
import '../screens/attendance/attendance_history_screen.dart';
import '../screens/attendance/select_lecture_screen.dart';
import '../screens/attendance/take_attendance_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/reports/attendance_report_screen.dart';
import '../screens/reports/student_report_screen.dart';
import '../screens/sections/enrollments_screen.dart';
import '../screens/sections/sections_list_screen.dart';
import '../screens/auth/change_password_screen.dart';
import '../screens/auth/first_run_setup_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/instructors/add_instructor_screen.dart';
import '../screens/instructors/instructors_list_screen.dart';
import '../screens/students/add_student_screen.dart';
import '../screens/students/student_details_screen.dart';
import '../screens/students/students_list_screen.dart';
import '../screens/subjects/add_subject_screen.dart';
import '../screens/subjects/subjects_list_screen.dart';
import '../screens/users/add_user_screen.dart';
import '../screens/users/users_list_screen.dart';
import '../screens/users/user_details_screen.dart';
import '../services/session_context.dart';
import '../utils/app_strings.dart';
import '../widgets/app_bar_actions.dart';
import '../widgets/app_drawer.dart';
import '../widgets/unauthorized_view.dart';
import 'permissions.dart';

/// Access rule of one route. Every route MUST pick one constructor, so a
/// forgotten rule is a compile error, not an open door (fail-closed).
class _RouteDef {
  const _RouteDef.public(this.builder) : permission = null, publicRoute = true;
  const _RouteDef.anyUser(this.builder)
    : permission = null,
      publicRoute = false;
  const _RouteDef.requires(this.permission, this.builder) : publicRoute = false;

  final WidgetBuilder builder;
  final Permission? permission;
  final bool publicRoute;
}

/// Route names are a CONTRACT (contract-change PR, 4 approvals).
/// To build your screen: replace the `_placeholder(...)` builder of YOUR route
/// with your screen widget and KEEP the permission.
class AppRoutes {
  // Auth
  static const login = '/login';
  static const firstRun = '/first-run';
  static const changePassword = '/change-password';
  static const dashboard = '/dashboard';
  // Users (admin)
  static const users = '/users';
  static const addUser = '/users/add';
  static const userDetails = '/users/details';
  // Students (Student 2)
  static const students = '/students';
  static const addStudent = '/students/add';
  static const studentDetails = '/students/details';
  // Instructors
  static const instructors = '/instructors';
  static const addInstructor = '/instructors/add';
  // Subjects (Student 2)
  static const subjects = '/subjects';
  static const addSubject = '/subjects/add';
  // Sections and lectures (Student 3)
  static const sections = '/sections';
  static const enrollments = '/sections/enrollments';
  static const lectures = '/lectures';
  static const addLecture = '/lectures/add';
  // Attendance and reports (Student 4)
  static const selectLecture = '/attendance/select';
  static const takeAttendance = '/attendance/take';
  static const attendanceHistory = '/attendance/history';
  static const attendanceCrud = '/attendance/manage';
  static const attendanceReport = '/reports/attendance';
  static const studentReport = '/reports/student';

  static final Map<String, _RouteDef> _routes = {
    login: _RouteDef.public((_) => const LoginScreen()),
    firstRun: _RouteDef.public((_) => const FirstRunSetupScreen()),
    changePassword: _RouteDef.anyUser((_) => const ChangePasswordScreen()),
    dashboard: _RouteDef.requires(
      Permission.viewDashboard,
      (_) => const DashboardScreen(),
    ),

    users: _RouteDef.requires(
      Permission.manageUsers,
      (_) => const UsersListScreen(),
    ),
    addUser: _RouteDef.requires(
      Permission.manageUsers,
      (_) => const AddUserScreen(),
    ),
    userDetails: _RouteDef.requires(
      Permission.manageUsers,
      (_) => const UserDetailsScreen(),
    ),

    instructors: _RouteDef.requires(
      Permission.viewInstructors,
      (_) => const InstructorsListScreen(),
    ),
    addInstructor: _RouteDef.requires(
      Permission.manageInstructors,
      (_) => const AddInstructorScreen(),
    ),

    students: _RouteDef.requires(
      Permission.viewStudents,
      (_) => const StudentsListScreen(),
    ),
    addStudent: _RouteDef.requires(
      Permission.manageStudents,
      (_) => const AddStudentScreen(),
    ),
    studentDetails: _RouteDef.requires(Permission.viewStudents, (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Student) {
        return StudentDetailsScreen(student: args);
      }
      return const _PlaceholderScreen('بيانات الطالب');
    }),
    subjects: _RouteDef.requires(
      Permission.manageSubjects,
      (_) => const SubjectsListScreen(),
    ),
    addSubject: _RouteDef.requires(
      Permission.manageSubjects,
      (_) => const AddSubjectScreen(),
    ),
    sections: _RouteDef.requires(
      Permission.manageSections,
      (_) => const SectionsListScreen(),
    ),
    enrollments: _RouteDef.requires(
      Permission.manageEnrollments,
      (_) => const EnrollmentsScreen(),
    ),
    lectures: _RouteDef.requires(
      Permission.viewLectures,
      (_) => const LecturesListScreen(),
    ),
    addLecture: _RouteDef.requires(
      Permission.manageLectures,
      (_) => const AddLectureScreen(),
    ),
    selectLecture: _RouteDef.requires(
      Permission.recordAttendance,
      (_) => const SelectLectureScreen(),
    ),
    takeAttendance: _RouteDef.requires(Permission.recordAttendance, (context) {
      final lecture = ModalRoute.of(context)?.settings.arguments;
      return lecture is Lecture
          ? TakeAttendanceScreen(lecture: lecture)
          : const SelectLectureScreen();
    }),
    attendanceHistory: _RouteDef.requires(
      Permission.viewAttendance,
      (_) => const AttendanceHistoryScreen(),
    ),
    attendanceCrud: _RouteDef.requires(
      Permission.viewAttendance,
      (_) => const AttendanceCrudScreen(),
    ),
    attendanceReport: _RouteDef.requires(
      Permission.viewReports,
      (_) => const AttendanceReportScreen(),
    ),
    studentReport: _RouteDef.requires(Permission.viewReports, (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return StudentReportScreen(initialStudentId: args is int ? args : null);
    }),
  };

  /// The route guard.
  static Route<dynamic> onGenerateRoute(
    RouteSettings settings,
    SessionContext session,
  ) {
    final def = _routes[settings.name];
    if (def == null) {
      return _page(
        settings,
        (_) => const _PlaceholderScreen(AppStrings.notFoundPage),
      );
    }
    if (def.publicRoute) return _page(settings, def.builder);

    if (!session.isLoggedIn) {
      return _page(const RouteSettings(name: login), _routes[login]!.builder);
    }
    final needed = def.permission;
    if (needed != null && !session.can(needed)) {
      return _page(settings, (_) => const UnauthorizedView());
    }
    return _page(settings, def.builder);
  }

  static MaterialPageRoute<dynamic> _page(
    RouteSettings settings,
    WidgetBuilder builder,
  ) => MaterialPageRoute(settings: settings, builder: builder);
}

/// Stand-in until the owner of the route delivers the real screen.
class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionContext>().user;
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: AppBarActions.of(context)),
      drawer: const AppDrawer(),
      body: Center(
        child: Text(
          user == null
              ? AppStrings.underConstruction
              : 'مرحباً ${user.fullName} (${user.role.arabicLabel})\n$title - ${AppStrings.underConstruction}',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
