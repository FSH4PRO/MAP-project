import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../config/permissions.dart';
import '../../models/attendance_report.dart';
import '../../providers/report_provider.dart';
import '../../services/session_context.dart';
import '../../utils/app_strings.dart';
import '../../utils/arabic_text.dart';
import '../../utils/date_helpers.dart';
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/status_view.dart';

class AttendanceReportScreen extends StatefulWidget {
  const AttendanceReportScreen({
    super.key,
    this.initialGroup = AttendanceReportGroup.overall,
    this.studentOnly = false,
    this.initialStudentId,
  });

  final AttendanceReportGroup initialGroup;
  final bool studentOnly;
  final int? initialStudentId;

  @override
  State<AttendanceReportScreen> createState() => _AttendanceReportScreenState();
}

class _AttendanceReportScreenState extends State<AttendanceReportScreen> {
  final _search = TextEditingController();
  late AttendanceReportGroup _group;
  DateTime? _fromDate;
  DateTime? _toDate;
  int? _studentId;
  int? _instructorId;
  int? _subjectId;
  int? _sectionId;
  int? _lectureId;
  String? _status;
  bool _loadedOptions = false;

  @override
  void initState() {
    super.initState();
    _studentId = widget.initialStudentId;
    _group = widget.studentOnly
        ? AttendanceReportGroup.student
        : widget.initialGroup;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _date(DateTime? date) => date == null
      ? ''
      : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime? date) =>
      date == null ? '' : formatArabicDate(_date(date));

  AttendanceReportFilter get _filter => AttendanceReportFilter(
    fromDate: _fromDate == null ? null : _date(_fromDate),
    toDate: _toDate == null ? null : _date(_toDate),
    studentId: _studentId,
    instructorId: _instructorId,
    subjectId: _subjectId,
    sectionId: _sectionId,
    lectureId: _lectureId,
    status: _status,
  );

  Future<void> _load() async {
    final provider = context.read<ReportProvider>();
    if (!_loadedOptions) {
      await provider.loadOptions();
      _loadedOptions = true;
    }
    if (mounted) {
      await provider.loadReport(group: _group, filter: _filter);
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final result = await showDatePicker(
      context: context,
      initialDate: (start ? _fromDate : _toDate) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (start) {
        _fromDate = result;
      } else {
        _toDate = result;
      }
    });
    await _load();
  }

  String _groupLabel(AttendanceReportGroup group) => switch (group) {
    AttendanceReportGroup.overall => AppStrings.overallAttendance,
    AttendanceReportGroup.student => AppStrings.byStudent,
    AttendanceReportGroup.lecture => AppStrings.byLecture,
    AttendanceReportGroup.section => AppStrings.bySection,
    AttendanceReportGroup.subject => AppStrings.bySubject,
    AttendanceReportGroup.instructor => AppStrings.byInstructor,
  };

  String _reportRowLabel(AttendanceReportRow row, AttendanceReportGroup group) {
    if (group == AttendanceReportGroup.overall) {
      return AppStrings.overallAttendance;
    }
    if (group == AttendanceReportGroup.section) {
      return row.label.replaceFirst('Section ', '${AppStrings.section} ');
    }
    if (group == AttendanceReportGroup.lecture) {
      final parts = row.label.split(' · ');
      if (parts.length >= 3) {
        return '${formatArabicDate(parts.first)} · ${parts.skip(1).join(' · ')}';
      }
    }
    return row.label;
  }

  List<AttendanceReportRow> _visibleRows(List<AttendanceReportRow> rows) {
    final query = normalizeSearchText(_search.text);
    if (query.isEmpty) return rows;
    return rows
        .where((row) => normalizeSearchText(row.label).contains(query))
        .toList();
  }

  String _csv(AttendanceReport report) {
    String cell(Object value) => '"${value.toString().replaceAll('"', '""')}"';
    final output = StringBuffer(
      'البيان,الجلسات_المتوقعة,السجلات,حاضر,غائب,متأخر,غياب_بعذر,نسبة_الحضور,نسبة_الغياب\n',
    );
    for (final row in report.rows) {
      output.writeln(
        [
          cell(_reportRowLabel(row, report.group)),
          row.expectedSessions,
          row.totalRecords,
          row.present,
          row.absent,
          row.late,
          row.excused,
          row.attendancePercentage.toStringAsFixed(2),
          row.absencePercentage.toStringAsFixed(2),
        ].join(','),
      );
    }
    return output.toString();
  }

  Future<void> _copyCsv(AttendanceReport report) async {
    await Clipboard.setData(ClipboardData(text: _csv(report)));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text(AppStrings.csvCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final options = provider.options;
    final report = provider.report;
    final session = context.read<SessionContext>();
    final rows = report == null
        ? const <AttendanceReportRow>[]
        : _visibleRows(report.rows);
    final status = provider.loading && report == null
        ? LoadStatus.loading
        : provider.error != null && report == null
        ? LoadStatus.error
        : rows.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.studentOnly
              ? AppStrings.studentReport
              : AppStrings.attendanceReport,
        ),
        actions: [
          ...AppBarActions.of(context),
          if (report != null)
            IconButton(
              tooltip: AppStrings.copyCsv,
              onPressed: () => _copyCsv(report),
              icon: const Icon(Icons.file_download_outlined),
            ),
          IconButton(
            tooltip: AppStrings.refreshReport,
            onPressed: provider.loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: ResponsiveContent(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (!widget.studentOnly)
                DropdownButtonFormField<AttendanceReportGroup>(
                  initialValue: _group,
                  decoration: InputDecoration(
                    labelText: AppStrings.reportGrouping,
                  ),
                  items: AttendanceReportGroup.values
                      .map(
                        (group) => DropdownMenuItem(
                          value: group,
                          child: Text(_groupLabel(group)),
                        ),
                      )
                      .toList(),
                  onChanged: (group) {
                    if (group == null) return;
                    setState(() => _group = group);
                    _load();
                  },
                ),
              const SizedBox(height: 8),
              if (options != null)
                Card(
                  child: ExpansionTile(
                    title: const Text(AppStrings.filters),
                    leading: const Icon(Icons.tune),
                    childrenPadding: const EdgeInsets.all(12),
                    children: [_filters(options, session)],
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: AppStrings.searchReportRows,
                ),
              ),
              if (report != null) ...[
                const SizedBox(height: 10),
                _SummaryCards(report: report),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    AppStrings.attendanceRateExplanation,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
              if (provider.error != null && report != null)
                Text(
                  provider.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 8),
              StatusView(
                status: status,
                emptyMessage: AppStrings.noReportMatches,
                errorMessage: provider.error,
                onRetry: _load,
                child: Column(
                  children: [
                    for (var index = 0; index < rows.length; index++) ...[
                      if (index > 0) const SizedBox(height: 6),
                      _ReportRowCard(
                        row: rows[index],
                        label: _reportRowLabel(rows[index], report!.group),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filters(AttendanceReportOptions? options, SessionContext session) {
    if (options == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = constraints.maxWidth < 260
            ? constraints.maxWidth
            : 260.0;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _optionDropdown(
              AppStrings.student,
              AppStrings.allStudents,
              options.students,
              _studentId,
              (value) => _studentId = value,
              width: fieldWidth,
            ),
            if (session.can(Permission.viewInstructors))
              _optionDropdown(
                AppStrings.instructor,
                AppStrings.allInstructors,
                options.instructors,
                _instructorId,
                (value) => _instructorId = value,
                width: fieldWidth,
              ),
            _optionDropdown(
              AppStrings.subject,
              AppStrings.allSubjects,
              options.subjects,
              _subjectId,
              (value) => _subjectId = value,
              width: fieldWidth,
            ),
            _optionDropdown(
              AppStrings.section,
              AppStrings.allSections,
              options.sections,
              _sectionId,
              (value) => _sectionId = value,
              width: fieldWidth,
            ),
            _optionDropdown(
              AppStrings.lecture,
              AppStrings.allLectures,
              options.lectures,
              _lectureId,
              (value) => _lectureId = value,
              width: fieldWidth,
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: fieldWidth),
              child: DropdownButton<String?>(
                isExpanded: true,
                value: _status,
                hint: const Text(
                  AppStrings.anyStatus,
                  overflow: TextOverflow.ellipsis,
                ),
                items: const [
                  DropdownMenuItem<String?>(
                    child: Text(
                      AppStrings.anyStatus,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'present',
                    child: Text(AppStrings.present),
                  ),
                  DropdownMenuItem(
                    value: 'absent',
                    child: Text(AppStrings.absent),
                  ),
                  DropdownMenuItem(value: 'late', child: Text(AppStrings.late)),
                  DropdownMenuItem(
                    value: 'excused',
                    child: Text(AppStrings.excused),
                  ),
                ],
                onChanged: (value) {
                  setState(() => _status = value);
                  _load();
                },
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _pickDate(start: true),
              icon: const Icon(Icons.calendar_today),
              label: Text(
                _fromDate == null
                    ? AppStrings.fromDate
                    : _displayDate(_fromDate),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _pickDate(start: false),
              icon: const Icon(Icons.event),
              label: Text(
                _toDate == null ? AppStrings.toDate : _displayDate(_toDate),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _fromDate = _toDate = null;
                  _studentId = _instructorId = _subjectId = _sectionId =
                      _lectureId = null;
                  _status = null;
                });
                _load();
              },
              child: const Text(
                AppStrings.clearFilters,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            FilledButton.tonal(
              onPressed: _load,
              child: const Text(
                AppStrings.applyFilters,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _optionDropdown(
    String label,
    String allLabel,
    List<ReportOption> options,
    int? selected,
    ValueChanged<int?> setValue, {
    required double width,
  }) => SizedBox(
    width: width,
    child: DropdownButtonFormField<int?>(
      isExpanded: true,
      initialValue: selected,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem<int?>(
          child: Text(allLabel, overflow: TextOverflow.ellipsis),
        ),
        ...options.map(
          (option) => DropdownMenuItem<int?>(
            value: option.id,
            child: Text(option.label, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() => setValue(value));
        _load();
      },
    ),
  );
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.report});
  final AttendanceReport report;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _Metric(
        AppStrings.records,
        formatArabicNumber(report.totalRecords),
        Icons.fact_check,
      ),
      _Metric(
        AppStrings.expectedSessions,
        formatArabicNumber(report.totalExpectedSessions),
        Icons.event_available,
      ),
      _Metric(
        AppStrings.present,
        formatArabicNumber(report.present),
        Icons.check_circle,
      ),
      _Metric(
        AppStrings.absent,
        formatArabicNumber(report.absent),
        Icons.cancel,
      ),
      _Metric(AppStrings.late, formatArabicNumber(report.late), Icons.schedule),
      _Metric(
        AppStrings.attendanceRate,
        report.attendancePercentageText,
        Icons.trending_up,
      ),
      _Metric(
        AppStrings.absencePercentage,
        formatArabicPercent(report.absencePercentage),
        Icons.trending_down,
      ),
    ],
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth < 158
          ? (constraints.maxWidth - 8).clamp(0.0, 150.0)
          : 150.0;
      return SizedBox(
        width: width,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20),
                const SizedBox(height: 6),
                Text(value, style: Theme.of(context).textTheme.titleLarge),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ReportRowCard extends StatelessWidget {
  const _ReportRowCard({required this.row, required this.label});
  final AttendanceReportRow row;
  final String label;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                '${AppStrings.records} ${formatArabicNumber(row.totalRecords)} / ${formatArabicNumber(row.expectedSessions)} ${AppStrings.expectedSessions}',
              ),
              Text(
                '${AppStrings.present} ${formatArabicNumber(row.present)} · ${AppStrings.absent} ${formatArabicNumber(row.absent)} · ${AppStrings.late} ${formatArabicNumber(row.late)} · ${AppStrings.excused} ${formatArabicNumber(row.excused)}',
              ),
              Text(
                '${AppStrings.attendanceRate} ${row.attendancePercentageText}',
              ),
              Text(
                '${AppStrings.absencePercentage} ${formatArabicPercent(row.absencePercentage)}',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
