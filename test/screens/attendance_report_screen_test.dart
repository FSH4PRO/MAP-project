import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/report_dao.dart';
import 'package:final_project/models/attendance_report.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/providers/report_provider.dart';
import 'package:final_project/screens/reports/attendance_report_screen.dart';
import 'package:final_project/services/report_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/utils/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('report screen remains within a narrow viewport', (tester) async {
    tester.view.physicalSize = const Size(280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = SessionContext()
      ..start(
        User(
          id: 1,
          username: 'report-admin',
          passwordHash: 'hash',
          fullName: 'Report Admin',
          role: UserRole.admin,
        ),
      );
    final provider = ReportProvider(_ReportService(session));
    await provider.loadOptions();
    await provider.loadReport(group: AttendanceReportGroup.overall);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ReportProvider>.value(value: provider),
          Provider<SessionContext>.value(value: session),
        ],
        child: const MaterialApp(
          home: AttendanceReportScreen(
            initialGroup: AttendanceReportGroup.student,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.filters));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(320, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _ReportService extends ReportService {
  _ReportService(SessionContext session)
    : super(
        reportDao: ReportDao(DatabaseHelper.forTesting()),
        session: session,
      );

  @override
  Future<AttendanceReportOptions> getFilterOptions() async =>
      const AttendanceReportOptions(
        students: [],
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
    rows: [
      const AttendanceReportRow(
        id: 1,
        label: 'Student One With A Long Report Name',
        expectedSessions: 10,
        totalRecords: 8,
        present: 6,
        absent: 1,
        late: 1,
        excused: 0,
        attendedSessions: 7,
        absenceSessions: 1,
      ),
    ],
  );
}
