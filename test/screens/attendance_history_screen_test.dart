import 'package:final_project/database/attendance_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/lecture_dao.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/lecture.dart';
import 'package:final_project/models/student.dart';
import 'package:final_project/providers/attendance_provider.dart';
import 'package:final_project/providers/lecture_provider.dart';
import 'package:final_project/providers/student_provider.dart';
import 'package:final_project/screens/attendance/attendance_history_screen.dart';
import 'package:final_project/services/attendance_service.dart';
import 'package:final_project/services/lecture_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/services/student_service.dart';
import 'package:final_project/utils/app_strings.dart';
import 'package:final_project/utils/arabic_locale_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(initializeArabicDateFormatting);

  testWidgets('subject selection filters history and combines with student search', (
    tester,
  ) async {
    final service = _HistoryAttendanceService();
    final database = DatabaseHelper.forTesting();
    final session = SessionContext();
    final attendanceProvider = AttendanceProvider(service);
    final lectureProvider = LectureProvider(
      _HistoryLectureService(database, session),
    );
    final studentProvider = StudentProvider(
      _HistoryStudentService(database, session),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(
            value: attendanceProvider,
          ),
          ChangeNotifierProvider<LectureProvider>.value(value: lectureProvider),
          ChangeNotifierProvider<StudentProvider>.value(value: studentProvider),
        ],
        child: const MaterialApp(home: AttendanceHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Student One'), findsNWidgets(2));
    expect(find.text('Student Two'), findsOneWidget);

    await tester.tap(find.text(AppStrings.filters));
    await tester.pumpAndSettle();
    final subjectFilter = find.byKey(
      const ValueKey('attendance-history-subject-filter'),
    );
    expect(subjectFilter, findsOneWidget);
    await tester.tap(subjectFilter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biology').last);
    await tester.pumpAndSettle();

    expect(service.filters.last.subjectId, 11);
    expect(
      tester.widget<DropdownButtonFormField<int?>>(
        find.byKey(const ValueKey('attendance-history-subject-filter')),
      ).initialValue,
      11,
    );
    await tester.tap(find.text(AppStrings.filters));
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsOneWidget);
    expect(find.text('Student Two'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Student Two');
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsNothing);
    expect(find.text('Student Two'), findsNWidgets(2));
    expect(service.filters.last.subjectId, 11);

    await tester.tap(find.text(AppStrings.filters));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.clearFilters));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.filters));
    await tester.pumpAndSettle();
    expect(service.filters.last.subjectId, isNull);
    expect(find.text('Student One'), findsNWidgets(2));
    expect(find.text('Student Two'), findsOneWidget);

    await database.close();
  });
}

class _HistoryAttendanceService extends AttendanceService {
  _HistoryAttendanceService()
    : this._(DatabaseHelper.forTesting());

  _HistoryAttendanceService._(DatabaseHelper database)
    : super(
        attendanceDao: AttendanceDao(database),
        studentDao: StudentDao(database),
        db: database,
        session: SessionContext(),
      );

  final List<AttendanceFilter> filters = [];

  static const _records = <Attendance>[
    Attendance(
      id: 1,
      lectureId: 101,
      studentId: 1,
      attendanceStatus: 'present',
    ),
    Attendance(
      id: 2,
      lectureId: 101,
      studentId: 2,
      attendanceStatus: 'absent',
    ),
    Attendance(
      id: 3,
      lectureId: 202,
      studentId: 1,
      attendanceStatus: 'late',
    ),
  ];

  @override
  Future<List<Attendance>> getAttendanceHistory({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async {
    filters.add(filter);
    return _records.where((record) {
      if (filter.subjectId != null &&
          record.lectureId != (filter.subjectId == 11 ? 101 : 202)) {
        return false;
      }
      if (filter.studentId != null && record.studentId != filter.studentId) {
        return false;
      }
      if (filter.lectureId != null && record.lectureId != filter.lectureId) {
        return false;
      }
      if (filter.status != null && record.attendanceStatus != filter.status) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<AttendanceStatistics> getAttendanceStatistics({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async => const AttendanceStatistics(
    total: 3,
    expectedSessions: 3,
    present: 1,
    absent: 1,
    late: 1,
    excused: 0,
    attendedSessions: 2,
  );
}

class _HistoryLectureService extends LectureService {
  _HistoryLectureService(DatabaseHelper database, SessionContext session)
    : super(
        lectureDao: LectureDao(database),
        sectionDao: SectionDao(database),
        db: database,
        session: session,
      );

  @override
  Future<List<Lecture>> listLectures({
    String? query,
    String? dateFrom,
    String? dateTo,
    int? subjectId,
    int? instructorFilterId,
  }) async => const [
    Lecture(
      id: 101,
      sectionId: 1,
      lectureDate: '2026-10-10',
      startTime: '09:00',
      endTime: '10:00',
      subjectName: 'Biology',
      sectionNumber: '1',
    ),
    Lecture(
      id: 202,
      sectionId: 2,
      lectureDate: '2026-10-11',
      startTime: '09:00',
      endTime: '10:00',
      subjectName: 'Physics',
      sectionNumber: '2',
    ),
  ];

  @override
  Future<LectureFilterOptions> filterOptions() async =>
      const LectureFilterOptions(
        subjects: [FilterOption(11, 'Biology'), FilterOption(22, 'Physics')],
      );
}

class _HistoryStudentService extends StudentService {
  _HistoryStudentService(DatabaseHelper database, SessionContext session)
    : super(
        studentDao: StudentDao(database),
        db: database,
        session: session,
      );

  @override
  Future<List<Student>> listStudents({
    bool includeInactive = false,
    String? query,
  }) async => const [
    Student(id: 1, studentNumber: 'ST-1', fullName: 'Student One'),
    Student(id: 2, studentNumber: 'ST-2', fullName: 'Student Two'),
  ];
}
