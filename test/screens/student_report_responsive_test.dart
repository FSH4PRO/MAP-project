import 'package:final_project/models/attendance_report.dart';
import 'package:final_project/providers/report_provider.dart';
import 'package:final_project/screens/reports/student_report_screen.dart';
import 'package:final_project/services/report_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  for (final size in <Size>[
    const Size(320, 640),
    const Size(640, 320),
    const Size(1024, 768),
  ]) {
    testWidgets('student report fits and scrolls at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = SessionContext();
      final provider = ReportProvider(_ResponsiveReportService(session));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ReportProvider>.value(value: provider),
            Provider<SessionContext>.value(value: session),
          ],
          child: const MaterialApp(home: StudentReportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Student 19'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Student 19'), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsOneWidget);
    });
  }
}

class _ResponsiveReportService implements ReportService {
  _ResponsiveReportService(SessionContext session);

  @override
  Future<AttendanceReportOptions> getFilterOptions() async =>
      const AttendanceReportOptions(
        students: [ReportOption(id: 1, label: 'Long student option name')],
        instructors: [],
        subjects: [],
        sections: [],
        lectures: [],
      );

  @override
  Future<AttendanceReport> getAttendanceReport({
    required AttendanceReportGroup group,
    AttendanceReportFilter filter = const AttendanceReportFilter(),
  }) async => AttendanceReport(
    group: group,
    rows: List.generate(
      20,
      (index) => AttendanceReportRow(
        id: index,
        label: index == 0
            ? 'A very long student name that should wrap correctly'
            : 'Student $index',
        expectedSessions: 12,
        totalRecords: 10,
        present: 8,
        absent: 2,
        late: 1,
        excused: 0,
        attendedSessions: 9,
        absenceSessions: 2,
      ),
    ),
  );
}
