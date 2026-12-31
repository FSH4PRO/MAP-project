import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';

import '../../models/enrollment.dart';
import '../../models/section.dart';
import '../../models/student.dart';
import '../../providers/enrollment_provider.dart';
import '../../providers/section_provider.dart';
import '../../providers/student_provider.dart';
import '../../utils/arabic_text.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/search_field.dart';
import '../../widgets/status_view.dart';

class EnrollmentsScreen extends StatefulWidget {
  const EnrollmentsScreen({super.key});

  @override
  State<EnrollmentsScreen> createState() => _EnrollmentsScreenState();
}

class _EnrollmentsScreenState extends State<EnrollmentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int? _selectedSectionId;
  bool _initialLoading = true;
  String? _initialError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    try {
      final sectionProvider = context.read<SectionProvider>();
      final studentProvider = context.read<StudentProvider>();
      final enrollmentProvider = context.read<EnrollmentProvider>();
      await sectionProvider.load();
      if (!mounted) return;
      final sectionError = sectionProvider.error;
      if (sectionError != null) throw StateError(sectionError);
      await studentProvider.load(includeInactive: true);
      if (!mounted) return;
      final studentError = studentProvider.error;
      if (studentError != null) throw StateError(studentError);
      final sections = sectionProvider.sections;
      if (sections.isNotEmpty) {
        setState(() => _selectedSectionId = sections.first.id);
        await enrollmentProvider.loadForSection(sections.first.id!);
      }
    } catch (e) {
      _initialError = e.toString().startsWith('Bad state: ')
          ? e.toString().substring('Bad state: '.length)
          : 'تعذّر تحميل بيانات التسجيل';
    } finally {
      if (mounted) setState(() => _initialLoading = false);
    }
  }

  Future<void> _selectSection(int? sectionId) async {
    if (sectionId == null) return;
    setState(() {
      _selectedSectionId = sectionId;
      _searchController.clear();
      _query = '';
    });
    await context.read<EnrollmentProvider>().loadForSection(sectionId);
  }

  Future<void> _addStudent() async {
    final enrollments = context.read<EnrollmentProvider>().items;
    final students = context.read<StudentProvider>().students;
    final activeIds = enrollments
        .where((item) => item.isActive)
        .map((item) => item.studentId)
        .toSet();
    final available = students
        .where(
          (student) => student.isActive && !activeIds.contains(student.id),
        )
        .toList();

    if (available.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('جميع الطلاب النشطين مسجّلون في هذه الشعبة'),
        ),
      );
      return;
    }

    final student = await showDialog<Student>(
      context: context,
      builder: (_) => _ChooseStudentDialog(students: available),
    );
    if (student == null || !mounted) return;

    final provider = context.read<EnrollmentProvider>();
    final ok = await provider.enrollStudent(student.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'تم تسجيل الطالب في الشعبة'
              : provider.error ?? 'تعذّر تسجيل الطالب',
        ),
      ),
    );
  }

  Future<void> _changeEnrollment(Enrollment enrollment) async {
    final active = enrollment.isActive;
    final confirmed = await ConfirmationDialog.show(
      context,
      title: active ? 'إلغاء تسجيل الطالب' : 'إعادة تسجيل الطالب',
      message: active
          ? 'هل تريد إلغاء تسجيل ${enrollment.studentName ?? 'الطالب'} من هذه الشعبة؟ سيبقى السجل محفوظاً.'
          : 'هل تريد إعادة تسجيل ${enrollment.studentName ?? 'الطالب'} في هذه الشعبة؟',
      confirmText: active ? 'إلغاء التسجيل' : 'إعادة التسجيل',
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<EnrollmentProvider>();
    final ok = active
        ? await provider.withdrawEnrollment(enrollment.id!)
        : await provider.restoreEnrollment(enrollment.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (active ? 'تم إلغاء التسجيل' : 'تمت إعادة التسجيل')
              : provider.error ?? 'تعذّر تحديث التسجيل',
        ),
      ),
    );
  }

  Future<void> _openStudentDetails(Enrollment enrollment) async {
    final students = context.read<StudentProvider>().students;
    Student? student;
    for (final item in students) {
      if (item.id == enrollment.studentId) {
        student = item;
        break;
      }
    }

    if (student == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر العثور على بيانات الطالب')),
      );
      return;
    }

    await Navigator.of(
      context,
    ).pushNamed(AppRoutes.studentDetails, arguments: student);
  }

  @override
  Widget build(BuildContext context) {
    final sections = context.watch<SectionProvider>().sections;
    final provider = context.watch<EnrollmentProvider>();

    final needle = normalizeSearchText(_query);
    final visibleItems = needle.isEmpty
        ? provider.items
        : provider.items
              .where(
                (e) => normalizeSearchText(
                  '${e.studentName ?? ''} ${e.studentNumber ?? ''}',
                ).contains(needle),
              )
              .toList();
    final activeCount = provider.items.where((e) => e.isActive).length;
    final withdrawnCount = provider.items.length - activeCount;

    final status = _initialLoading || provider.loading && provider.items.isEmpty
        ? LoadStatus.loading
        : _initialError != null
        ? LoadStatus.error
        : _selectedSectionId == null
        ? LoadStatus.empty
        : provider.error != null && provider.items.isEmpty
        ? LoadStatus.error
        : provider.items.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تسجيل الطلاب في الشعب'),
        actions: [
          ...AppBarActions.of(context),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _selectedSectionId == null
                ? _initialize
                : () => provider.loadForSection(_selectedSectionId!),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      floatingActionButton: _selectedSectionId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: provider.busy ? null : _addStudent,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('تسجيل طالب'),
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPadding = constraints.maxWidth >= 600 ? 24.0 : 12.0;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      DropdownButtonFormField<int>(
                        value: _selectedSectionId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'اختر الشعبة',
                          prefixIcon: Icon(Icons.class_outlined),
                        ),
                        items: sections
                            .map(
                              (Section section) => DropdownMenuItem<int>(
                                value: section.id,
                                child: Text(
                                  '${section.subjectName ?? ''} - شعبة ${section.sectionNumber} (${section.academicYear})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: _initialLoading ? null : _selectSection,
                      ),
                      if (_selectedSectionId != null) ...[
                        const SizedBox(height: 12),
                        SearchField(
                          controller: _searchController,
                          hintText: 'بحث باسم الطالب أو رقمه الجامعي',
                          onSearch: (value) => setState(() => _query = value),
                        ),
                        if (provider.items.isNotEmpty)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                needle.isEmpty
                                    ? 'مسجّل: $activeCount • منسحب: $withdrawnCount'
                                    : visibleItems.isEmpty
                                    ? 'لا توجد نتائج مطابقة'
                                    : 'نتائج البحث: ${visibleItems.length}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 12),
                      Expanded(
                        child: StatusView(
                          status: status,
                          emptyMessage: sections.isEmpty
                              ? 'لا توجد شعب لإدارة التسجيل فيها'
                              : 'لا يوجد طلاب مسجّلون في هذه الشعبة',
                          errorMessage: _initialError ?? provider.error,
                          onRetry: _initialize,
                          child: RefreshIndicator(
                            onRefresh: () =>
                                provider.loadForSection(_selectedSectionId!),
                            child: ListView.separated(
                              padding: const EdgeInsets.only(bottom: 80),
                              itemCount: visibleItems.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, index) {
                                final enrollment = visibleItems[index];
                                final studentName =
                                    enrollment.studentName ?? 'طالب';
                                final studentNumber =
                                    enrollment.studentNumber ?? '';
                                final enrollmentDate =
                                    enrollment.enrolledAt ?? 'غير معروف';
                                final statusChip = Chip(
                                  label: Text(
                                    enrollment.isActive ? 'مسجّل' : 'منسحب',
                                  ),
                                  visualDensity: VisualDensity.compact,
                                );
                                final toggleButton = IconButton(
                                  tooltip: enrollment.isActive
                                      ? 'إلغاء التسجيل'
                                      : 'إعادة التسجيل',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: provider.busy
                                      ? null
                                      : () => _changeEnrollment(enrollment),
                                  icon: Icon(
                                    enrollment.isActive
                                        ? Icons.person_remove_outlined
                                        : Icons.person_add_alt_1,
                                  ),
                                );

                                return Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () =>
                                        _openStudentDetails(enrollment),
                                    child: LayoutBuilder(
                                      builder: (context, cardConstraints) {
                                        final compact =
                                            cardConstraints.maxWidth < 480;
                                        final studentDetails = Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              studentName,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(
                                                context,
                                              ).textTheme.titleMedium,
                                            ),
                                            Text(
                                              '$studentNumber\n'
                                              'تاريخ التسجيل: $enrollmentDate',
                                              maxLines: compact ? 3 : 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        );
                                        final studentAvatar = CircleAvatar(
                                          child: Text(
                                            studentName.isEmpty
                                                ? '?'
                                                : studentName[0],
                                          ),
                                        );

                                        if (compact) {
                                          return Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                Row(
                                                  children: [
                                                    studentAvatar,
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: studentDetails,
                                                    ),
                                                  ],
                                                ),
                                                Align(
                                                  alignment:
                                                      AlignmentDirectional
                                                          .centerEnd,
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      statusChip,
                                                      toggleButton,
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }

                                        return Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                start: 16,
                                                end: 8,
                                              ),
                                          child: Row(
                                            children: [
                                              studentAvatar,
                                              const SizedBox(width: 16),
                                              Expanded(child: studentDetails),
                                              const SizedBox(width: 12),
                                              statusChip,
                                              toggleButton,
                                            ],
                                          ),
                                        );
                                      },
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
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChooseStudentDialog extends StatefulWidget {
  const _ChooseStudentDialog({required this.students});
  final List<Student> students;

  @override
  State<_ChooseStudentDialog> createState() => _ChooseStudentDialogState();
}

class _ChooseStudentDialogState extends State<_ChooseStudentDialog> {
  int? _studentId;

  @override
  void initState() {
    super.initState();
    _studentId = widget.students.first.id;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تسجيل طالب في الشعبة'),
      content: DropdownButtonFormField<int>(
        value: _studentId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'الطالب'),
        items: widget.students
            .map(
              (student) => DropdownMenuItem<int>(
                value: student.id,
                child: Text(
                  '${student.fullName} (${student.studentNumber})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: (value) => setState(() => _studentId = value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _studentId == null
              ? null
              : () => Navigator.of(context).pop(
                  widget.students.firstWhere(
                    (student) => student.id == _studentId,
                  ),
                ),
          child: const Text('تسجيل'),
        ),
      ],
    );
  }
}
