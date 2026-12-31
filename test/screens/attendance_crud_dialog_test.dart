import 'package:final_project/database/attendance_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/student.dart';
import 'package:final_project/providers/attendance_provider.dart';
import 'package:final_project/screens/attendance/attendance_crud_screen.dart';
import 'package:final_project/services/attendance_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/utils/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  const statuses = <String, String>{
    'present': AppStrings.present,
    'absent': AppStrings.absent,
    'late': AppStrings.late,
    'excused': AppStrings.excused,
  };

  testWidgets('create dialog opens with all four selectable statuses', (
    tester,
  ) async {
    final service = _CapturingAttendanceService();
    await _showDialog(tester, service: service);

    final dropdown = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>).last,
    );
    expect(dropdown.initialValue, 'present');

    for (final entry in statuses.entries) {
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsWidgets);
      await tester.tap(find.text(entry.value).last);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsWidgets);
    }
  });

  testWidgets('edit dialog selects saved status and persists changed status', (
    tester,
  ) async {
    final service = _CapturingAttendanceService();
    const existing = Attendance(
      id: 8,
      lectureId: 21,
      studentId: 3,
      attendanceStatus: 'absent',
      notes: 'Original note',
      recordedBy: 4,
      recordedAt: '2026-10-12T09:00:00',
    );
    await _showDialog(tester, service: service, attendance: existing);

    final dropdown = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>).last,
    );
    expect(dropdown.initialValue, 'absent');
    expect(find.text(AppStrings.absent), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.late).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.saveChanges));
    await tester.pumpAndSettle();

    expect(service.updated, isNotNull);
    expect(service.updated!.id, existing.id);
    expect(service.updated!.attendanceStatus, 'late');
    expect(service.updated!.notes, existing.notes);
    expect(service.updated!.recordedBy, existing.recordedBy);
    expect(service.updated!.recordedAt, existing.recordedAt);
  });

  testWidgets('create validates lecture and preserves optional notes', (
    tester,
  ) async {
    final service = _CapturingAttendanceService();
    await _showDialog(tester, service: service, initialLectureId: null);

    await tester.tap(find.text(AppStrings.recordAttendance).last);
    await tester.pumpAndSettle();
    expect(service.created, isNull);

    await tester.enterText(find.byType(TextFormField).first, '32');
    await tester.enterText(find.byType(TextFormField).last, 'Manual note');
    await tester.tap(find.text(AppStrings.recordAttendance).last);
    await tester.pumpAndSettle();

    expect(service.created, isNotNull);
    expect(service.created!.lectureId, 32);
    expect(service.created!.studentId, 3);
    expect(service.created!.attendanceStatus, 'present');
    expect(service.created!.notes, 'Manual note');
  });
}

Future<void> _showDialog(
  WidgetTester tester, {
  required _CapturingAttendanceService service,
  Attendance? attendance,
  int? initialLectureId = 32,
}) async {
  final provider = AttendanceProvider(service);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AttendanceProvider>.value(value: provider),
        Provider<SessionContext>.value(value: SessionContext()),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AttendanceFormDialog(
                  students: const [
                    Student(id: 3, studentNumber: 'S-3', fullName: 'Student'),
                  ],
                  attendance: attendance,
                  initialLectureId: initialLectureId,
                  initialStudentId: 3,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

class _CapturingAttendanceService extends AttendanceService {
  _CapturingAttendanceService()
    : super(
        attendanceDao: AttendanceDao(DatabaseHelper.forTesting()),
        studentDao: StudentDao(DatabaseHelper.forTesting()),
        db: DatabaseHelper.forTesting(),
        session: SessionContext(),
      );

  Attendance? created;
  Attendance? updated;

  @override
  Future<int> createAttendance(Attendance attendance) async {
    created = attendance;
    return 1;
  }

  @override
  Future<void> updateAttendance(Attendance attendance) async {
    updated = attendance;
  }
}
