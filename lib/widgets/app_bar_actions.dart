import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_routes.dart';
import '../providers/attendance_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/enrollment_provider.dart';
import '../providers/instructor_provider.dart';
import '../providers/lecture_provider.dart';
import '../providers/report_provider.dart';
import '../providers/section_provider.dart';
import '../providers/student_provider.dart';
import '../providers/subject_provider.dart';
import '../providers/user_provider.dart';
import '../utils/app_strings.dart';

/// The two icons every AppBar shows: change password and logout (FR4, FR5).
class AppBarActions {
  static List<Widget> of(BuildContext context) => [
    IconButton(
      icon: const Icon(Icons.key),
      tooltip: AppStrings.changePassword,
      onPressed: () =>
          Navigator.of(context).pushNamed(AppRoutes.changePassword),
    ),
    IconButton(
      icon: const Icon(Icons.logout),
      tooltip: AppStrings.logout,
      onPressed: () => logout(context),
    ),
  ];

  /// Clears the session, then drops the whole navigation stack.
  static Future<void> logout(BuildContext context) async {
    // Nullable lookups: a screen test may register only some providers.
    final resets = <void Function()?>[
      context.read<UserProvider?>()?.reset,
      context.read<InstructorProvider?>()?.reset,
      context.read<StudentProvider?>()?.reset,
      context.read<SubjectProvider?>()?.reset,
      context.read<SectionProvider?>()?.reset,
      context.read<EnrollmentProvider?>()?.reset,
      context.read<LectureProvider?>()?.reset,
      context.read<AttendanceProvider?>()?.reset,
      context.read<ReportProvider?>()?.reset,
      context.read<DashboardProvider?>()?.reset,
    ];
    await context.read<AuthProvider>().logout();
    for (final reset in resets) {
      reset?.call();
    }
    if (!context.mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }
}
