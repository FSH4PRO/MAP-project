import 'package:flutter/material.dart';

import '../../models/attendance_report.dart';
import 'attendance_report_screen.dart';

/// Student-focused report view. The shared report UI supplies live database
/// student options, filters, totals, and the same denominator documentation.
class StudentReportScreen extends StatelessWidget {
  const StudentReportScreen({super.key, this.initialStudentId});

  final int? initialStudentId;

  @override
  Widget build(BuildContext context) => AttendanceReportScreen(
    initialGroup: AttendanceReportGroup.student,
    studentOnly: true,
    initialStudentId: initialStudentId,
  );
}
