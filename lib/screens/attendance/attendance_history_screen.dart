import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/attendance.dart';
import '../../models/lecture.dart';
import '../../models/student.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/lecture_provider.dart';
import '../../providers/student_provider.dart';
import '../../utils/app_strings.dart';
import '../../utils/arabic_text.dart';
import '../../utils/date_helpers.dart';
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/status_view.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  final _search = TextEditingController();
  int? _subjectId;
  int? _lectureId;
  String? _status;
  DateTime? _from;
  DateTime? _to;
  int _filterGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyFilters());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _date(DateTime? value) => value == null
      ? ''
      : '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime? value) =>
      value == null ? '' : formatArabicDate(_date(value));

  AttendanceFilter get _filter => AttendanceFilter(
    subjectId: _subjectId,
    lectureId: _lectureId,
    status: _status,
    fromDate: _date(_from).isEmpty ? null : _date(_from),
    toDate: _date(_to).isEmpty ? null : _date(_to),
  );

  Future<void> _applyFilters() async {
    final generation = ++_filterGeneration;
    final subjectId = _subjectId;
    final fromDate = _from == null ? null : _date(_from);
    final toDate = _to == null ? null : _date(_to);
    final initialAttendanceFilter = _filter;
    final lectures = context.read<LectureProvider>();
    final students = context.read<StudentProvider>();
    final attendance = context.read<AttendanceProvider>();
    await Future.wait([
      lectures.load(
        query: '',
        filter: LectureFilter(
          subjectId: subjectId,
          dateFrom: fromDate,
          dateTo: toDate,
        ),
      ),
      lectures.loadFilterOptions(),
      students.load(includeInactive: true),
      attendance.loadHistory(filter: initialAttendanceFilter),
      attendance.loadStatistics(filter: initialAttendanceFilter),
    ]);
    if (!mounted || generation != _filterGeneration) return;

    final validLectureIds = lectures.error == null
        ? lectures.lectures
              .where((lecture) {
                if (subjectId != null && lecture.subjectId != subjectId) {
                  return false;
                }
                if (fromDate != null &&
                    lecture.lectureDate.compareTo(fromDate) < 0) {
                  return false;
                }
                if (toDate != null &&
                    lecture.lectureDate.compareTo(toDate) > 0) {
                  return false;
                }
                return true;
              })
              .map((lecture) => lecture.id)
              .toSet()
        : <int?>{};
    final selectionInvalid =
        _lectureId != null && !validLectureIds.contains(_lectureId);
    if (selectionInvalid) {
      setState(() => _lectureId = null);
    }
    if (!mounted || generation != _filterGeneration) return;

    if (selectionInvalid) {
      final filter = _filter;
      await Future.wait([
        attendance.loadHistory(filter: filter),
        attendance.loadStatistics(filter: filter),
      ]);
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
    await _applyFilters();
  }

  String _statusLabel(String value) => switch (value) {
    'present' => AppStrings.present,
    'absent' => AppStrings.absent,
    'late' => AppStrings.late,
    'excused' => AppStrings.excused,
    _ => value,
  };

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceProvider>();
    final students = context.watch<StudentProvider>().students;
    final lectureProvider = context.watch<LectureProvider>();
    final lectures = lectureProvider.lectures;
    final displayedLectures =
        (lectureProvider.loading || lectureProvider.error != null
                ? const <Lecture>[]
                : lectures)
            .where((lecture) {
              if (_subjectId != null && lecture.subjectId != _subjectId) {
                return false;
              }
              if (_from != null &&
                  lecture.lectureDate.compareTo(_date(_from)) < 0) {
                return false;
              }
              if (_to != null &&
                  lecture.lectureDate.compareTo(_date(_to)) > 0) {
                return false;
              }
              return true;
            })
            .toList();
    final selectedLectureId =
        displayedLectures.any((lecture) => lecture.id == _lectureId)
        ? _lectureId
        : null;
    final studentsById = {for (final student in students) student.id: student};
    final lecturesById = {for (final lecture in lectures) lecture.id: lecture};
    final filteredRecords = attendance.attendance;
    final query = normalizeSearchText(_search.text);
    final records = filteredRecords.where((record) {
      if (query.isEmpty) return true;
      final student = studentsById[record.studentId];
      return normalizeSearchText(
        '${student?.fullName ?? ''} ${student?.studentNumber ?? ''}',
      ).contains(query);
    }).toList();
    final loadStatus = attendance.loading && attendance.attendance.isEmpty
        ? LoadStatus.loading
        : attendance.error != null && attendance.attendance.isEmpty
        ? LoadStatus.error
        : records.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;
    final stats = attendance.statistics;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.attendanceHistory),
        actions: [
          ...AppBarActions.of(context),
          IconButton(
            tooltip: AppStrings.refreshHistory,
            onPressed: _applyFilters,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: ResponsiveContent(
        child: Column(
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: AppStrings.searchStudentNameOrNumber,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.tune),
                title: const Text(AppStrings.filters),
                childrenPadding: const EdgeInsets.all(12),
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.38,
                    ),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 190),
                            child: DropdownButtonFormField<int?>(
                              key: const ValueKey(
                                'attendance-history-subject-filter',
                              ),
                              isExpanded: true,
                              initialValue: _subjectId,
                              decoration: const InputDecoration(
                                labelText: AppStrings.subject,
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  child: Text(AppStrings.allSubjects),
                                ),
                                ...context
                                    .watch<LectureProvider>()
                                    .subjectOptions
                                    .map(
                                      (subject) => DropdownMenuItem<int?>(
                                        key: ValueKey(
                                          'attendance-history-subject-option-${subject.id}',
                                        ),
                                        value: subject.id,
                                        child: Text(
                                          subject.label,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                              ],
                              onChanged: (value) {
                                setState(() => _subjectId = value);
                                _applyFilters();
                              },
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 190),
                            child: DropdownButtonFormField<int?>(
                              key: ValueKey(
                                'attendance-history-lecture-filter-$_subjectId-$selectedLectureId',
                              ),
                              isExpanded: true,
                              initialValue: selectedLectureId,
                              decoration: InputDecoration(
                                labelText: AppStrings.lecture,
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  child: Text(AppStrings.allLectures),
                                ),
                                ...displayedLectures.map(
                                  (lecture) => DropdownMenuItem<int?>(
                                    key: ValueKey(
                                      'attendance-history-lecture-option-${lecture.id}',
                                    ),
                                    value: lecture.id,
                                    child: Text(
                                      '${lecture.subjectName ?? AppStrings.subject} · ${formatArabicDate(lecture.lectureDate)}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() => _lectureId = value);
                                _applyFilters();
                              },
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 150),
                            child: DropdownButtonFormField<String?>(
                              isExpanded: true,
                              initialValue: _status,
                              decoration: InputDecoration(
                                labelText: AppStrings.attendanceStatus,
                              ),
                              items: const [
                                DropdownMenuItem<String?>(
                                  child: Text(AppStrings.allStatuses),
                                ),
                                DropdownMenuItem(
                                  value: 'present',
                                  child: Text(AppStrings.present),
                                ),
                                DropdownMenuItem(
                                  value: 'absent',
                                  child: Text(AppStrings.absent),
                                ),
                                DropdownMenuItem(
                                  value: 'late',
                                  child: Text(AppStrings.late),
                                ),
                                DropdownMenuItem(
                                  value: 'excused',
                                  child: Text(AppStrings.excused),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() => _status = value);
                                _applyFilters();
                              },
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('attendance-history-from-date'),
                            onPressed: () => _pickDate(start: true),
                            icon: const Icon(Icons.calendar_today),
                            label: Text(
                              _from == null
                                  ? AppStrings.fromDate
                                  : _displayDate(_from),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _pickDate(start: false),
                            icon: const Icon(Icons.event),
                            label: Text(
                              _to == null
                                  ? AppStrings.toDate
                                  : _displayDate(_to),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _search.clear();
                                _lectureId = null;
                                _subjectId = null;
                                _status = null;
                                _from = null;
                                _to = null;
                              });
                              _applyFilters();
                            },
                            child: const Text(AppStrings.clearFilters),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (stats != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceAround,
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      Text(
                        '${AppStrings.total} ${formatArabicNumber(stats.total)}',
                      ),
                      Text(
                        '${AppStrings.present} ${formatArabicNumber(stats.present)}',
                      ),
                      Text(
                        '${AppStrings.late} ${formatArabicNumber(stats.late)}',
                      ),
                      Text(
                        '${AppStrings.absent} ${formatArabicNumber(stats.absent)}',
                      ),
                      Text(
                        '${AppStrings.excused} ${formatArabicNumber(stats.excused)}',
                      ),
                      Text(
                        '${AppStrings.attendanceRate} ${formatArabicPercent(stats.attendanceRate * 100, fractionDigits: 0)}',
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (_subjectId != null)
              Expanded(
                flex: 1,
                child: _SubjectLectureHistory(
                  lectures: displayedLectures
                      .where(
                        (lecture) =>
                            _lectureId == null || lecture.id == _lectureId,
                      )
                      .toList(),
                  records: filteredRecords,
                ),
              ),
            if (_subjectId != null) const Divider(height: 1),
            Expanded(
              child: StatusView(
                status: loadStatus,
                emptyMessage: AppStrings.noMatchingAttendance,
                errorMessage: attendance.error,
                onRetry: _applyFilters,
                child: RefreshIndicator(
                  onRefresh: _applyFilters,
                  child: ListView.separated(
                    itemCount: records.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final record = records[index];
                      final Student? student = studentsById[record.studentId];
                      final Lecture? lecture = lecturesById[record.lectureId];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person),
                          ),
                          title: Text(
                            student?.fullName ??
                                '${AppStrings.student} ${formatArabicNumber(record.studentId)}',
                          ),
                          subtitle: Text(
                            '${student?.studentNumber ?? ''} · ${lecture?.subjectName ?? '${AppStrings.lecture} ${formatArabicNumber(record.lectureId)}'} · ${lecture == null ? '' : formatArabicDate(lecture.lectureDate)} · ${_statusLabel(record.attendanceStatus)}',
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectLectureHistory extends StatelessWidget {
  const _SubjectLectureHistory({required this.lectures, required this.records});

  final List<Lecture> lectures;
  final List<Attendance> records;

  @override
  Widget build(BuildContext context) {
    if (lectures.isEmpty) return const SizedBox.shrink();
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            AppStrings.lectures,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final lecture in lectures)
          Card(
            child: ListTile(
              key: ValueKey('subject-lecture-${lecture.id}'),
              leading: const Icon(Icons.event),
              title: Text(
                '${formatArabicDate(lecture.lectureDate)} · ${AppStrings.section} ${lecture.sectionNumber ?? ''}',
              ),
              subtitle: Text(
                key: !records.any((record) => record.lectureId == lecture.id)
                    ? ValueKey('subject-lecture-empty-${lecture.id}')
                    : ValueKey('subject-lecture-records-${lecture.id}'),
                records.any((record) => record.lectureId == lecture.id)
                    ? '${AppStrings.attendanceRecords}: ${formatArabicNumber(records.where((record) => record.lectureId == lecture.id).length)}'
                    : 'لا توجد سجلات حضور لهذه المحاضرة',
              ),
            ),
          ),
      ],
    );
  }
}
