import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';

import '../../config/permissions.dart';
import '../../models/instructor.dart';
import '../../models/section.dart';
import '../../models/subject.dart';
import '../../providers/instructor_provider.dart';
import '../../providers/section_provider.dart';
import '../../providers/subject_provider.dart';
import '../details/section_details_screen.dart';
import '../../services/session_context.dart';
import '../../utils/validators.dart' as validators;
import '../../widgets/app_text_field.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/search_field.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/status_view.dart';

class SectionsListScreen extends StatefulWidget {
  const SectionsListScreen({super.key});

  @override
  State<SectionsListScreen> createState() => _SectionsListScreenState();
}

class _SectionsListScreenState extends State<SectionsListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SectionProvider>().load();
      context.read<SubjectProvider>().load(includeInactive: true);
      context.read<InstructorProvider>().load();
    });
  }

  Future<void> _reload([String? query]) => context.read<SectionProvider>().load(
    query: query ?? _searchController.text,
  );

  Future<void> _openForm({Section? section}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SectionFormDialog(section: section),
    );
    if (!mounted) return;
    if (saved == true) {
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            section == null ? 'تمت إضافة الشعبة' : 'تم تعديل الشعبة',
          ),
        ),
      );
    }
  }

  Future<void> _deleteSection(Section section) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'حذف الشعبة',
      message:
          'هل تريد حذف ${section.displayName}؟ لا يمكن حذف شعبة مرتبطة بتسجيل طلاب أو بمحاضرات.',
      confirmText: 'حذف',
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<SectionProvider>();
    final success = await provider.delete(section.id!);
    if (!mounted) return;
    if (success) {
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم حذف الشعبة')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.error ?? 'تعذّر حذف الشعبة')),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SectionProvider>();
    final canManage = context.read<SessionContext>().can(
      Permission.manageSections,
    );

    final status = provider.loading && provider.sections.isEmpty
        ? LoadStatus.loading
        : provider.error != null && provider.sections.isEmpty
        ? LoadStatus.error
        : provider.sections.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الشعب الدراسية'),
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
              label: const Text('إضافة شعبة'),
            )
          : null,
      body: ResponsiveContent(
        child: Column(
          children: [
            SearchField(
              controller: _searchController,
              hintText: 'بحث بالمادة أو رقم الشعبة أو المدرّس',
              onSearch: (value) => _reload(value),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: StatusView(
                status: status,
                emptyMessage: 'لا توجد شعب دراسية',
                errorMessage: provider.error,
                onRetry: () => _reload(),
                child: RefreshIndicator(
                  onRefresh: () => _reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.only(top: 8, bottom: 80),
                    itemCount: provider.sections.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final section = provider.sections[index];
                      return Card(
                        child: ListTile(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SectionDetailsScreen(section: section),
                            ),
                          ),
                          leading: const CircleAvatar(
                            child: Icon(Icons.class_outlined),
                          ),
                          title: Text(section.displayName),
                          subtitle: Text(
                            '${section.subjectCode ?? ''} • ${section.semester} '
                            '• ${section.academicYear}\n'
                            'المدرّس: ${section.instructorName ?? 'غير محدد'}\n'
                            'الطلاب المسجّلون: ${section.enrolledCount}',
                          ),
                          isThreeLine: true,
                          trailing: canManage
                              ? PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _openForm(section: section);
                                    } else if (value == 'delete') {
                                      _deleteSection(section);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('تعديل'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('حذف'),
                                    ),
                                  ],
                                )
                              : null,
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

class _SectionFormDialog extends StatefulWidget {
  const _SectionFormDialog({this.section});
  final Section? section;

  @override
  State<_SectionFormDialog> createState() => _SectionFormDialogState();
}

class _SectionFormDialogState extends State<_SectionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _semester = TextEditingController();
  final _year = TextEditingController();

  int? _subjectId;
  int? _instructorId;
  String? _error;

  static final List<String> _academicYearOptions = List.generate(
    2100 - 2025 + 1,
    (index) {
      final startYear = 2025 + index;
      return '$startYear-${startYear + 1}';
    },
  );

  bool get _isEdit => widget.section != null;

  @override
  void initState() {
    super.initState();
    final section = widget.section;
    if (section != null) {
      _subjectId = section.subjectId;
      _instructorId = section.instructorId;
      _number.text = section.sectionNumber;
      _semester.text = section.semester;
      _year.text = section.academicYear;
    }
  }

  @override
  void dispose() {
    _number.dispose();
    _semester.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final subjectId = _subjectId;
    final instructorId = _instructorId;
    if (subjectId == null || instructorId == null) return;

    final provider = context.read<SectionProvider>();
    final ok = _isEdit
        ? await provider.update(
            id: widget.section!.id!,
            subjectId: subjectId,
            instructorId: instructorId,
            sectionNumber: _number.text,
            semester: _semester.text,
            academicYear: _year.text,
          )
        : await provider.create(
            subjectId: subjectId,
            instructorId: instructorId,
            sectionNumber: _number.text,
            semester: _semester.text,
            academicYear: _year.text,
          );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = provider.error ?? 'تعذّر حفظ الشعبة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = context.watch<SubjectProvider>().subjects;
    final instructors = context.watch<InstructorProvider>().items;
    final busy = context.watch<SectionProvider>().busy;
    final dialogWidth = (MediaQuery.sizeOf(context).width * 0.9)
        .clamp(0.0, 600.0)
        .toDouble();

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(_isEdit ? 'تعديل الشعبة' : 'إضافة شعبة'),
      content: SizedBox(
        width: dialogWidth,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<int>(
                  value: _subjectId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'المادة'),
                  items: subjects
                      .map(
                        (Subject subject) => DropdownMenuItem<int>(
                          value: subject.id,
                          child: Text(
                            '${subject.subjectCode} - ${subject.subjectName}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => _subjectId = value),
                  validator: (value) => value == null ? 'اختر المادة' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _instructorId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'المدرّس'),
                  items: instructors
                      .map(
                        (InstructorInfo instructor) => DropdownMenuItem<int>(
                          value: instructor.id,
                          child: Text(
                            instructor.fullName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => _instructorId = value),
                  validator: (value) => value == null ? 'اختر المدرّس' : null,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'رقم الشعبة',
                  controller: _number,
                  validator: (value) =>
                      validators.required(value, 'رقم الشعبة مطلوب') ??
                      validators.maxLength(value, 30, 'رقم الشعبة'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _semester.text.isEmpty ? null : _semester.text,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'الفصل الدراسي'),
                  items:
                      [
                            ...validators.semesterOptions,
                            // Keep an old free-text value selectable while editing.
                            if (_semester.text.isNotEmpty &&
                                !validators.semesterOptions.contains(
                                  _semester.text,
                                ))
                              _semester.text,
                          ]
                          .map(
                            (value) => DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => _semester.text = value ?? ''),
                  validator: (value) => (value == null || value.isEmpty)
                      ? 'اختر الفصل الدراسي'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _academicYearOptions.contains(_year.text)
                      ? _year.text
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'العام الأكاديمي',
                  ),
                  items: _academicYearOptions
                      .map(
                        (year) => DropdownMenuItem<String>(
                          value: year,
                          child: Text(year),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => _year.text = value ?? ''),
                  validator: validators.academicYear,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: busy ? null : _submit,
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
