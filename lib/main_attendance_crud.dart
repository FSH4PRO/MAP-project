import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'config/app_routes.dart';
import 'config/permissions.dart';
import 'database/attendance_dao.dart';
import 'database/database_helper.dart';
import 'database/db_platform.dart';
import 'database/instructor_dao.dart';
import 'database/student_dao.dart';
import 'database/user_dao.dart';
import 'providers/attendance_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/student_provider.dart';
import 'screens/attendance/attendance_crud_screen.dart';
import 'screens/auth/first_run_setup_screen.dart';
import 'screens/auth/login_screen.dart';
import 'services/attendance_service.dart';
import 'services/auth_service.dart';
import 'services/session_context.dart';
import 'services/student_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_strings.dart';
import 'utils/arabic_locale_data.dart';
import 'widgets/unauthorized_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeArabicDateFormatting();
  initDatabaseFactory();

  final db = DatabaseHelper.instance;
  final session = SessionContext();
  final userDao = UserDao(db);
  final instructorDao = InstructorDao(db);
  final studentDao = StudentDao(db);
  final attendanceDao = AttendanceDao(db);

  final authService = AuthService(
    userDao: userDao,
    instructorDao: instructorDao,
    db: db,
    session: session,
  );
  final studentService = StudentService(
    studentDao: studentDao,
    db: db,
    session: session,
  );
  final attendanceService = AttendanceService(
    attendanceDao: attendanceDao,
    studentDao: studentDao,
    db: db,
    session: session,
  );

  runApp(
    MultiProvider(
      providers: [
        Provider<DatabaseHelper>.value(value: db),
        Provider<SessionContext>.value(value: session),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(authService, session)..init(),
        ),
        ChangeNotifierProvider(create: (_) => StudentProvider(studentService)),
        ChangeNotifierProvider(
          create: (_) => AttendanceProvider(attendanceService),
        ),
      ],
      child: _AttendanceCrudApp(session: session),
    ),
  );
}

class _AttendanceCrudApp extends StatelessWidget {
  const _AttendanceCrudApp({required this.session});

  final SessionContext session;

  Route<dynamic> _generateRoute(RouteSettings settings) {
    if (settings.name == AppRoutes.dashboard &&
        session.isLoggedIn &&
        session.can(Permission.viewDashboard)) {
      if (!session.can(Permission.viewAttendance)) {
        return MaterialPageRoute<dynamic>(
          settings: settings,
          builder: (_) => const UnauthorizedView(),
        );
      }
      return MaterialPageRoute<dynamic>(
        settings: settings,
        builder: (_) => const AttendanceCrudScreen(),
      );
    }
    return AppRoutes.onGenerateRoute(settings, session);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: AppStrings.appName,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    locale: const Locale(AppConfig.localeCode),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const _AttendanceBootstrap(),
    onGenerateRoute: _generateRoute,
  );
}

class _AttendanceBootstrap extends StatelessWidget {
  const _AttendanceBootstrap();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.initError != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(auth.initError!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: auth.init,
                child: const Text(AppStrings.retry),
              ),
            ],
          ),
        ),
      );
    }
    return auth.needsFirstRun
        ? const FirstRunSetupScreen()
        : const LoginScreen();
  }
}
