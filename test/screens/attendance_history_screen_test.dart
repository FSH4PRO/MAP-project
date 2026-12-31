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

  testWidgets(
    'subject selection filters history and combines with student search',
    (tester) async {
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
            ChangeNotifierProvider<LectureProvider>.value(
              value: lectureProvider,
            ),
            ChangeNotifierProvider<StudentProvider>.value(
              value: studentProvider,
            ),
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
      await tester.tap(find.text('PHY-11 · Physics').last);
      await tester.pumpAndSettle();

      expect(service.filters.last.subjectId, 11);
      expect(lectureProvider.lectures.map((lecture) => lecture.id), [101, 303]);
      expect(
        tester
            .widget<DropdownButtonFormField<int?>>(
              find.byKey(const ValueKey('attendance-history-subject-filter')),
            )
            .initialValue,
        11,
      );
      await tester.tap(find.text(AppStrings.filters));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subject-lecture-303')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('subject-lecture-empty-303')),
        findsOneWidget,
      );
      expect(find.text('Student One'), findsOneWidget);
      expect(find.text('Student Two'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Student Two');
      await tester.pumpAndSettle();
      expect(find.text('Student One'), findsNothing);
      expect(find.text('Student Two'), findsNWidgets(2));
      expect(service.filters.last.subjectId, 11);

      await tester.enterText(find.byType(TextField).first, 'Missing Student');
      await tester.pumpAndSettle();
      expect(find.text('Student One'), findsNothing);
      expect(find.text('Student Two'), findsNothing);
      expect(find.text(AppStrings.noMatchingAttendance), findsOneWidget);
      expect(
        find.byKey(const ValueKey('subject-lecture-records-101')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('subject-lecture-empty-101')),
        findsNothing,
      );

      await tester.tap(find.text(AppStrings.filters));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.clearFilters));
      await tester.pumpAndSettle();
      expect(service.filters.last.subjectId, isNull);
      expect(
        lectureProvider.lectures.map((lecture) => lecture.id),
        containsAll([101, 202, 303]),
      );

      final subjectDropdown = find.byKey(
        const ValueKey('attendance-history-subject-filter'),
      );
      await tester.tap(subjectDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('PHY-22 · Physics').last);
      await tester.pumpAndSettle();
      expect(lectureProvider.lectures.map((lecture) => lecture.id), [202]);
      final lectureDropdown = _lectureDropdown();
      await tester.tap(lectureDropdown);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('attendance-history-lecture-option-202')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButtonFormField<int?>>(lectureDropdown)
            .initialValue,
        202,
      );
      await tester.tap(subjectDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('PHY-11 · Physics').last);
      await tester.pumpAndSettle();
      expect(lectureProvider.lectures.map((lecture) => lecture.id), [101, 303]);
      expect(
        tester
            .widget<DropdownButtonFormField<int?>>(lectureDropdown)
            .initialValue,
        isNull,
      );
      expect(find.text('Student One'), findsOneWidget);
      expect(find.text('Student Two'), findsNothing);

      await tester.tap(lectureDropdown);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('attendance-history-lecture-option-101')),
      );
      await tester.pumpAndSettle();
      expect(_selectedLectureId(tester), 101);

      final tomorrow = DateTime.now().toLocal().add(const Duration(days: 1));
      final fromDateButton = find.byKey(
        const ValueKey('attendance-history-from-date'),
      );
      await tester.ensureVisible(fromDateButton);
      await tester.tap(fromDateButton);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      // The picker opens on the current month; on its last day, tomorrow is
      // on the next page.
      if (tomorrow.month != DateTime.now().month) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('${tomorrow.day}').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);

      expect(service.filters.last.fromDate, _dateOnly(tomorrow));
      expect(service.filters.last.lectureId, isNull);
      expect(_selectedLectureId(tester), isNull);

      await database.close();
    },
  );

  testWidgets('attendance history filters do not overflow on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = DatabaseHelper.forTesting();
    final session = SessionContext();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(
            value: AttendanceProvider(_HistoryAttendanceService()),
          ),
          ChangeNotifierProvider<LectureProvider>.value(
            value: LectureProvider(_HistoryLectureService(database, session)),
          ),
          ChangeNotifierProvider<StudentProvider>.value(
            value: StudentProvider(_HistoryStudentService(database, session)),
          ),
        ],
        child: const MaterialApp(home: AttendanceHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(AppStrings.filters));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await database.close();
  });
}

Finder _lectureDropdown() => find.byWidgetPredicate(
  (widget) =>
      widget is DropdownButtonFormField<int?> &&
      widget.key.toString().contains('attendance-history-lecture-filter'),
);

int? _selectedLectureId(WidgetTester tester) => tester
    .widget<DropdownButtonFormField<int?>>(_lectureDropdown())
    .initialValue;

class _HistoryAttendanceService extends AttendanceService {
  _HistoryAttendanceService() : this._(DatabaseHelper.forTesting());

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
    Attendance(id: 2, lectureId: 101, studentId: 2, attendanceStatus: 'absent'),
    Attendance(id: 3, lectureId: 202, studentId: 1, attendanceStatus: 'late'),
  ];

  @override
  Future<List<Attendance>> getAttendanceHistory({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async {
    filters.add(filter);
    final today = _dateOnly(DateTime.now().toLocal());
    final tomorrow = _dateOnly(
      DateTime.now().toLocal().add(const Duration(days: 1)),
    );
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
      final lectureDate = record.lectureId == 303 ? tomorrow : today;
      if (filter.fromDate != null &&
          lectureDate.compareTo(filter.fromDate!) < 0) {
        return false;
      }
      if (filter.toDate != null && lectureDate.compareTo(filter.toDate!) > 0) {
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
  }) async {
    final today = DateTime.now().toLocal();
    final tomorrow = today.add(const Duration(days: 1));
    final allLectures = <Lecture>[
      Lecture(
        id: 101,
        sectionId: 1,
        lectureDate: _dateOnly(today),
        startTime: '09:00',
        endTime: '10:00',
        subjectId: 11,
        subjectName: 'Physics',
        sectionNumber: '1',
      ),
      Lecture(
        id: 202,
        sectionId: 2,
        lectureDate: _dateOnly(today),
        startTime: '09:00',
        endTime: '10:00',
        subjectId: 22,
        subjectName: 'Physics',
        sectionNumber: '2',
      ),
      Lecture(
        id: 303,
        sectionId: 3,
        lectureDate: _dateOnly(tomorrow),
        startTime: '09:00',
        endTime: '10:00',
        subjectId: 11,
        subjectName: 'Physics',
        sectionNumber: '3',
      ),
    ];
    return allLectures.where((lecture) {
      if (subjectId != null && lecture.subjectId != subjectId) return false;
      if (dateFrom != null && lecture.lectureDate.compareTo(dateFrom) < 0) {
        return false;
      }
      if (dateTo != null && lecture.lectureDate.compareTo(dateTo) > 0) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<LectureFilterOptions> filterOptions() async =>
      const LectureFilterOptions(
        subjects: [
          FilterOption(11, 'PHY-11 · Physics'),
          FilterOption(22, 'PHY-22 · Physics'),
        ],
      );
}

String _dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class _HistoryStudentService extends StudentService {
  _HistoryStudentService(DatabaseHelper database, SessionContext session)
    : super(studentDao: StudentDao(database), db: database, session: session);

  @override
  Future<List<Student>> listStudents({
    bool includeInactive = false,
    String? query,
  }) async => const [
    Student(id: 1, studentNumber: 'ST-1', fullName: 'Student One'),
    Student(id: 2, studentNumber: 'ST-2', fullName: 'Student Two'),
  ];
}
