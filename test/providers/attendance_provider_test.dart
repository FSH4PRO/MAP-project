import 'dart:async';

import 'package:final_project/config/app_routes.dart';
import 'package:final_project/database/attendance_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/lecture_dao.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/database/student_dao.dart';
import 'package:final_project/errors/app_exception.dart';
import 'package:final_project/models/attendance.dart';
import 'package:final_project/models/enums.dart';
import 'package:final_project/models/lecture.dart';
import 'package:final_project/models/student.dart';
import 'package:final_project/models/user.dart';
import 'package:final_project/providers/attendance_provider.dart';
import 'package:final_project/providers/lecture_provider.dart';
import 'package:final_project/screens/attendance/select_lecture_screen.dart';
import 'package:final_project/screens/attendance/take_attendance_screen.dart';
import 'package:final_project/services/attendance_service.dart';
import 'package:final_project/services/lecture_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:final_project/utils/arabic_locale_data.dart';
import 'package:final_project/utils/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() async {
    await initializeArabicDateFormatting();
  });

  group('AttendanceProvider roster loading', () {
    late _ControlledAttendanceService service;
    late AttendanceProvider provider;

    setUp(() {
      service = _ControlledAttendanceService();
      provider = AttendanceProvider(service);
    });

    test(
      'clears the previous roster immediately when lecture changes',
      () async {
        final firstLoad = provider.loadRoster(1);
        service.rosterRequests[1]!.complete([_student(10, 'First lecture')]);
        await firstLoad;

        final secondLoad = provider.loadRoster(2);

        expect(provider.roster, isEmpty);
        expect(provider.rosterLectureId, 2);
        expect(provider.rosterLoaded, isFalse);
        expect(provider.loading, isTrue);

        service.rosterRequests[2]!.complete([_student(20, 'Second lecture')]);
        await secondLoad;
      },
    );

    test('failed loading cannot leave the previous roster available', () async {
      final firstLoad = provider.loadRoster(1);
      service.rosterRequests[1]!.complete([_student(10, 'First lecture')]);
      await firstLoad;

      final secondLoad = provider.loadRoster(2);
      service.rosterRequests[2]!.completeError(
        const ValidationException('تعذر تحميل الطلاب'),
      );
      await secondLoad;

      expect(provider.roster, isEmpty);
      expect(provider.rosterLectureId, 2);
      expect(provider.rosterLoaded, isFalse);
      expect(provider.loading, isFalse);
      expect(provider.error, isNotNull);
    });

    test(
      'an older overlapping request cannot overwrite the latest result',
      () async {
        final olderLoad = provider.loadRoster(1);
        final newerLoad = provider.loadRoster(2);

        service.rosterRequests[2]!.complete([_student(20, 'Newest lecture')]);
        await newerLoad;
        service.rosterRequests[1]!.complete([_student(10, 'Older lecture')]);
        await olderLoad;

        expect(provider.rosterLectureId, 2);
        expect(provider.rosterLoaded, isTrue);
        expect(provider.roster.map((student) => student.id), [20]);
        expect(provider.loading, isFalse);
      },
    );
  });

  group('TakeAttendanceScreen roster safety', () {
    testWidgets(
      'selecting a lecture opens attendance with only its section roster',
      (tester) async {
        final database = DatabaseHelper.forTesting();
        final session = SessionContext()
          ..start(
            const User(
              username: 'attendance-instructor',
              passwordHash: 'hash',
              fullName: 'Attendance Instructor',
              role: UserRole.instructor,
            ),
            instructorId: 7,
          );
        final lectureProvider = LectureProvider(
          _LectureSelectionService(database, session),
        );
        final attendanceService = _ControlledAttendanceService();
        final attendanceProvider = AttendanceProvider(attendanceService);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<SessionContext>.value(value: session),
              ChangeNotifierProvider<LectureProvider>.value(
                value: lectureProvider,
              ),
              ChangeNotifierProvider<AttendanceProvider>.value(
                value: attendanceProvider,
              ),
            ],
            child: MaterialApp(
              home: const SelectLectureScreen(),
              onGenerateRoute: (settings) =>
                  AppRoutes.onGenerateRoute(settings, session),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Selected Subject'), findsOneWidget);
        expect(find.textContaining('Other Subject'), findsOneWidget);
        await tester.tap(find.textContaining('Selected Subject'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TakeAttendanceScreen), findsOneWidget);
        expect(attendanceService.rosterRequests[41], isNotNull);
        attendanceService.rosterRequests[41]!.complete([
          _student(101, 'Selected section student one'),
          _student(102, 'Selected section student two'),
        ]);
        await tester.pumpAndSettle();

        expect(find.text('Selected section student one'), findsOneWidget);
        expect(find.text('Selected section student two'), findsOneWidget);
        expect(find.text('Other section student'), findsNothing);
        await database.close();
      },
    );

    testWidgets('save is disabled during loading and after failure', (
      tester,
    ) async {
      final service = _ControlledAttendanceService();
      final provider = AttendanceProvider(service);
      final hostKey = GlobalKey<_TakeAttendanceHostState>();

      await tester.pumpWidget(
        _TakeAttendanceHost(key: hostKey, provider: provider),
      );
      await tester.pump();

      expect(_saveButton(tester).onPressed, isNull);
      service.rosterRequests[1]!.completeError(
        const ValidationException('تعذر تحميل الطلاب'),
      );
      await tester.pumpAndSettle();

      expect(find.text('تعذر تحميل الطلاب'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNull);
      expect(service.savedRecords, isEmpty);
    });

    testWidgets('successful save shows confirmation and keeps screen ready', (
      tester,
    ) async {
      final service = _ControlledAttendanceService();
      final provider = AttendanceProvider(service);

      await tester.pumpWidget(_TakeAttendanceHost(provider: provider));
      await tester.pump();
      service.rosterRequests[1]!.complete([_student(10, 'Ready student')]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('الكل غائب'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('take-attendance-save')));
      await tester.pumpAndSettle();

      expect(service.savedRecords, hasLength(1));
      expect(find.text(AppStrings.attendanceSaved), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNotNull);
      expect(provider.error, isNull);
    });

    testWidgets('failed save shows error without success confirmation', (
      tester,
    ) async {
      final service = _ControlledAttendanceService()
        ..saveError = const ValidationException('Attendance save rejected');
      final provider = AttendanceProvider(service);

      await tester.pumpWidget(_TakeAttendanceHost(provider: provider));
      await tester.pump();
      service.rosterRequests[1]!.complete([_student(10, 'Ready student')]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('الكل غائب'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('take-attendance-save')));
      await tester.pumpAndSettle();

      expect(service.savedRecords, isEmpty);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Attendance save rejected'),
        ),
        findsOneWidget,
      );
      expect(find.text(AppStrings.attendanceSaved), findsNothing);
      expect(provider.error, 'Attendance save rejected');

      // A failed save stays retryable, and the retry clears the error.
      expect(_saveButton(tester).onPressed, isNotNull);
      service.saveError = null;
      await tester.tap(find.byKey(const ValueKey('take-attendance-save')));
      await tester.pumpAndSettle();
      expect(service.savedRecords, hasLength(1));
      expect(provider.error, isNull);
    });

    testWidgets('empty roster cannot be submitted', (tester) async {
      final service = _ControlledAttendanceService();
      final provider = AttendanceProvider(service);

      await tester.pumpWidget(_TakeAttendanceHost(provider: provider));
      await tester.pump();
      service.rosterRequests[1]!.complete(const []);
      await tester.pumpAndSettle();

      expect(_saveButton(tester).onPressed, isNull);
      expect(service.savedRecords, isEmpty);
    });

    testWidgets(
      'switching lectures hides stale students and submits only the new roster',
      (tester) async {
        final service = _ControlledAttendanceService();
        final provider = AttendanceProvider(service);
        final hostKey = GlobalKey<_TakeAttendanceHostState>();
        const shared = Student(
          id: 2,
          studentNumber: 'S-2',
          fullName: 'Shared student',
        );

        await tester.pumpWidget(
          _TakeAttendanceHost(key: hostKey, provider: provider),
        );
        await tester.pump();
        service.rosterRequests[1]!.complete([
          shared,
          _student(1, 'Old only student'),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('Old only student'), findsOneWidget);

        hostKey.currentState!.showLecture(2);
        await tester.pump();

        expect(find.text('Old only student'), findsNothing);
        expect(_saveButton(tester).onPressed, isNull);

        service.rosterRequests[2]!.complete([
          shared,
          _student(3, 'New only student'),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('New only student'), findsOneWidget);
        expect(find.text('Old only student'), findsNothing);

        await tester.tap(find.text('الكل غائب'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('take-attendance-save')));
        await tester.pumpAndSettle();

        expect(service.savedRecords, hasLength(1));
        expect(service.savedRecords.single.map((row) => row.lectureId), [2, 2]);
        expect(service.savedRecords.single.map((row) => row.studentId), [2, 3]);
      },
    );
  });

  group('AttendanceProvider statistics request ordering', () {
    test(
      'late success and failure cannot replace the newest statistics',
      () async {
        final service = _ControlledStatisticsAttendanceService();
        final provider = AttendanceProvider(service);

        final older = provider.loadStatistics(
          filter: const AttendanceFilter(subjectId: 1),
        );
        final newer = provider.loadStatistics(
          filter: const AttendanceFilter(subjectId: 2),
        );
        service.statisticsRequests[2]!.complete(_statistics(20));
        await newer;
        service.statisticsRequests[1]!.completeError(
          const ValidationException('Old request failed'),
        );
        await older;

        expect(provider.statistics!.total, 20);
        expect(provider.error, isNull);

        final oldReload = provider.loadStatistics(
          filter: const AttendanceFilter(subjectId: 3),
        );
        final latestReload = provider.loadStatistics(
          filter: const AttendanceFilter(subjectId: 4),
        );
        service.statisticsRequests[4]!.completeError(
          const ValidationException('Latest request failed'),
        );
        await latestReload;
        service.statisticsRequests[3]!.complete(_statistics(30));
        await oldReload;

        expect(provider.statistics!.total, 20);
        expect(provider.error, isNotNull);
      },
    );

    test('changing history filters invalidates pending statistics', () async {
      final service = _ControlledStatisticsAttendanceService();
      final provider = AttendanceProvider(service);

      final oldStatistics = provider.loadStatistics(
        filter: const AttendanceFilter(subjectId: 1),
      );
      await provider.loadHistory(filter: const AttendanceFilter(subjectId: 2));
      service.statisticsRequests[1]!.complete(_statistics(10));
      await oldStatistics;

      expect(provider.statistics, isNull);
    });
  });
}

FloatingActionButton _saveButton(WidgetTester tester) =>
    tester.widget<FloatingActionButton>(
      find.byKey(const ValueKey('take-attendance-save')),
    );

Student _student(int id, String name) =>
    Student(id: id, studentNumber: 'S-$id', fullName: name);

class _ControlledAttendanceService extends AttendanceService {
  _ControlledAttendanceService() : this._(DatabaseHelper.forTesting());

  _ControlledAttendanceService._(DatabaseHelper db)
    : super(
        attendanceDao: AttendanceDao(db),
        studentDao: StudentDao(db),
        db: db,
        session: SessionContext(),
      );

  final Map<int, Completer<List<Student>>> rosterRequests = {};
  final List<List<Attendance>> savedRecords = [];
  Object? saveError;

  @override
  Future<List<Student>> getEnrolledStudentsForLecture(int lectureId) =>
      (rosterRequests[lectureId] ??= Completer<List<Student>>()).future;

  @override
  Future<List<Attendance>> getAttendanceByLecture(int lectureId) async =>
      const [];

  @override
  Future<void> saveLectureAttendance(List<Attendance> records) async {
    if (saveError != null) throw saveError!;
    savedRecords.add(List.unmodifiable(records));
  }
}

class _LectureSelectionService extends LectureService {
  _LectureSelectionService(DatabaseHelper database, SessionContext session)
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
      id: 41,
      sectionId: 7,
      lectureDate: '2026-10-12',
      startTime: '09:00',
      endTime: '10:00',
      subjectName: 'Selected Subject',
      sectionNumber: '1',
    ),
    Lecture(
      id: 42,
      sectionId: 8,
      lectureDate: '2026-10-12',
      startTime: '11:00',
      endTime: '12:00',
      subjectName: 'Other Subject',
      sectionNumber: '2',
    ),
  ];
}

class _ControlledStatisticsAttendanceService extends AttendanceService {
  _ControlledStatisticsAttendanceService()
    : this._(DatabaseHelper.forTesting());

  _ControlledStatisticsAttendanceService._(DatabaseHelper db)
    : super(
        attendanceDao: AttendanceDao(db),
        studentDao: StudentDao(db),
        db: db,
        session: SessionContext(),
      );

  final Map<int, Completer<AttendanceStatistics>> statisticsRequests = {};

  @override
  Future<AttendanceStatistics> getAttendanceStatistics({
    AttendanceFilter filter = const AttendanceFilter(),
  }) =>
      (statisticsRequests[filter.subjectId!] ??=
              Completer<AttendanceStatistics>())
          .future;
}

AttendanceStatistics _statistics(int total) => AttendanceStatistics(
  total: total,
  expectedSessions: total,
  present: total,
  absent: 0,
  late: 0,
  excused: 0,
  attendedSessions: total,
);

class _TakeAttendanceHost extends StatefulWidget {
  const _TakeAttendanceHost({super.key, required this.provider});

  final AttendanceProvider provider;

  @override
  State<_TakeAttendanceHost> createState() => _TakeAttendanceHostState();
}

class _TakeAttendanceHostState extends State<_TakeAttendanceHost> {
  int _lectureId = 1;

  void showLecture(int lectureId) => setState(() => _lectureId = lectureId);

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<AttendanceProvider>.value(value: widget.provider),
      Provider<SessionContext>.value(value: SessionContext()),
    ],
    child: MaterialApp(
      home: TakeAttendanceScreen(lecture: _lecture(_lectureId)),
    ),
  );
}

Lecture _lecture(int id) => Lecture(
  id: id,
  sectionId: id,
  lectureDate: '2026-10-12',
  startTime: '09:00',
  endTime: '10:00',
  subjectName: 'مادة تجريبية',
  sectionNumber: '$id',
);
