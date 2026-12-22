import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';

import '../../config/app_routes.dart';
import '../../config/permissions.dart';
import '../../models/lecture.dart';
import '../../providers/lecture_provider.dart';
import '../details/lecture_details_screen.dart';
import '../../services/session_context.dart';
import '../../utils/date_helpers.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/search_field.dart';
import '../../widgets/status_view.dart';

enum _DateRange { all, today, week, custom }

class LecturesListScreen extends StatefulWidget {
  const LecturesListScreen({super.key});

  @override
  State<LecturesListScreen> createState() => _LecturesListScreenState();
}

class _LecturesListScreenState extends State<LecturesListScreen> {
  final TextEditingController _searchController = TextEditingController();
  _DateRange _range = _DateRange.all;
  String? _customDate;
  int? _subjectId;
  int? _instructorId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<LectureProvider>();
      provider.load(query: '', filter: const LectureFilter());
      provider.loadFilterOptions();
    });
  }

  bool get _hasFilters =>
      _range != _DateRange.all || _subjectId != null || _instructorId != null;

  LectureFilter _currentFilter() {
    String? from;
    String? to;
    switch (_range) {
      case _DateRange.all:
        break;
      case _DateRange.today:
        from = to = DateHelpers.today();
      case _DateRange.week:
        final week = DateHelpers.weekRange();
        from = week.from;
        to = week.to;
      case _DateRange.custom:
        from = to = _customDate;
    }
    return LectureFilter(
      dateFrom: from,
      dateTo: to,
      subjectId: _subjectId,
      instructorId: _instructorId,
    );
  }

  Future<void> _reload([String? query]) => context.read<LectureProvider>().load(
    query: query ?? _searchController.text,
    filter: _currentFilter(),
  );

  Future<void> _setRange(_DateRange range) async {
    setState(() => _range = range);
    await _reload();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateHelpers.parseDate(_customDate) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _range = _DateRange.custom;
      _customDate = DateHelpers.formatDate(picked);
    });
    await _reload();
  }

  Future<void> _clearFilters() async {
    setState(() {
      _range = _DateRange.all;
      _customDate = null;
      _subjectId = null;
      _instructorId = null;
    });
    await _reload();
  }

  Widget _buildFilters(LectureProvider provider) {
    final subjects = provider.subjectOptions;
    final instructors = provider.instructorOptions;
    final subjectValue = subjects.any((o) => o.id == _subjectId)
        ? _subjectId
        : null;
    final instructorValue = instructors.any((o) => o.id == _instructorId)
        ? _instructorId
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('الكل'),
                selected: _range == _DateRange.all,
                onSelected: (_) => _setRange(_DateRange.all),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('اليوم'),
                selected: _range == _DateRange.today,
                onSelected: (_) => _setRange(_DateRange.today),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('هذا الأسبوع'),
                selected: _range == _DateRange.week,
                onSelected: (_) => _setRange(_DateRange.week),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                avatar: const Icon(Icons.calendar_month, size: 18),
                label: Text(
                  _range == _DateRange.custom && _customDate != null
                      ? _customDate!
                      : 'تاريخ محدد',
                ),
                selected: _range == _DateRange.custom,
                onSelected: (_) => _pickDate(),
              ),
              if (_hasFilters) ...[
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.filter_alt_off, size: 18),
                  label: const Text('مسح التصفية'),
                  onPressed: _clearFilters,
                ),
              ],
            ],
          ),
        ),
        if (subjects.isNotEmpty || instructors.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              if (subjects.isNotEmpty)
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: subjectValue,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'المادة',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('كل المواد'),
                      ),
                      ...subjects.map(
                        (o) => DropdownMenuItem<int?>(
                          value: o.id,
                          child: Text(o.label, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _subjectId = value);
                      _reload();
                    },
                  ),
                ),
              if (subjects.isNotEmpty && instructors.isNotEmpty)
                const SizedBox(width: 8),
              if (instructors.isNotEmpty)
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: instructorValue,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'المدرّس',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('كل المدرّسين'),
                      ),
                      ...instructors.map(
                        (o) => DropdownMenuItem<int?>(
                          value: o.id,
                          child: Text(o.label, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _instructorId = value);
                      _reload();
                    },
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _openForm({Lecture? lecture}) async {
    await Navigator.of(
      context,
    ).pushNamed(AppRoutes.addLecture, arguments: lecture);
    if (mounted) await _reload();
  }

  Future<void> _cancelLecture(Lecture lecture) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'إلغاء المحاضرة',
      message:
          'هل تريد إلغاء محاضرة ${lecture.subjectName ?? ''} بتاريخ ${lecture.lectureDate}؟ سيبقى سجل المحاضرة محفوظاً.',
      confirmText: 'إلغاء المحاضرة',
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<LectureProvider>();
    final ok = await provider.cancel(lecture.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'تم إلغاء المحاضرة' : provider.error ?? 'تعذّر إلغاء المحاضرة',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LectureProvider>();
    final session = context.read<SessionContext>();
    final canManage = session.can(Permission.manageLectures);

    final status = provider.loading && provider.lectures.isEmpty
        ? LoadStatus.loading
        : provider.error != null && provider.lectures.isEmpty
        ? LoadStatus.error
        : provider.lectures.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;

    return Scaffold(
      appBar: AppBar(
        title: const Text('جدول المحاضرات'),
        actions: [
          ...AppBarActions.of(context),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _reload(),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('إضافة محاضرة'),
            )
          : null,
      body: ResponsiveContent(
        child: Column(
          children: [
            SearchField(
              controller: _searchController,
              hintText: 'بحث بالمادة أو الشعبة أو التاريخ أو المدرّس',
              onSearch: (value) => _reload(value),
            ),
            const SizedBox(height: 8),
            _buildFilters(provider),
            const SizedBox(height: 8),
            Expanded(
              child: StatusView(
                status: status,
                emptyMessage:
                    _hasFilters || _searchController.text.trim().isNotEmpty
                    ? 'لا توجد محاضرات مطابقة للبحث أو التصفية'
                    : 'لا توجد محاضرات مجدولة',
                errorMessage: provider.error,
                onRetry: () => _reload(),
                child: RefreshIndicator(
                  onRefresh: () => _reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.only(top: 8, bottom: 80),
                    itemCount: provider.lectures.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final lecture = provider.lectures[index];
                      final cancelled = lecture.isCancelled;
                      return Card(
                        child: ListTile(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  LectureDetailsScreen(lecture: lecture),
                            ),
                          ),
                          leading: CircleAvatar(
                            child: Icon(
                              cancelled ? Icons.event_busy : Icons.event,
                            ),
                          ),
                          title: Text(
                            '${lecture.subjectName ?? 'مادة'} - شعبة ${lecture.sectionNumber ?? ''}',
                          ),
                          subtitle: Text(
                            '${lecture.lectureDate} • ${lecture.startTime} - ${lecture.endTime}\n'
                            'المدرّس: ${lecture.instructorName ?? 'غير محدد'}\n'
                            'الحالة: ${cancelled
                                ? 'ملغاة'
                                : lecture.status == Lecture.completedStatus
                                ? 'منتهية'
                                : 'مجدولة'}'
                            '${lecture.topic == null ? '' : '\n${lecture.topic}'}',
                          ),
                          isThreeLine: true,
                          trailing: canManage && !cancelled
                              ? PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _openForm(lecture: lecture);
                                    } else if (value == 'cancel') {
                                      _cancelLecture(lecture);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('تعديل'),
                                    ),
                                    if (!cancelled)
                                      const PopupMenuItem(
                                        value: 'cancel',
                                        child: Text('إلغاء المحاضرة'),
                                      ),
                                  ],
                                )
                              : Chip(
                                  label: Text(
                                    cancelled
                                        ? 'ملغاة'
                                        : lecture.status ==
                                              Lecture.completedStatus
                                        ? 'منتهية'
                                        : 'مجدولة',
                                  ),
                                  visualDensity: VisualDensity.compact,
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
