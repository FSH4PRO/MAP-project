import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';

import '../../config/app_routes.dart';
import '../../config/permissions.dart';
import '../../models/lecture.dart';
import '../../providers/lecture_provider.dart';
import '../../services/session_context.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/search_field.dart';
import '../../widgets/status_view.dart';

class LecturesListScreen extends StatefulWidget {
  const LecturesListScreen({super.key});

  @override
  State<LecturesListScreen> createState() => _LecturesListScreenState();
}

class _LecturesListScreenState extends State<LecturesListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LectureProvider>().load();
    });
  }

  Future<void> _reload([String? query]) => context.read<LectureProvider>().load(
    query: query ?? _searchController.text,
  );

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
            Expanded(
              child: StatusView(
                status: status,
                emptyMessage: 'لا توجد محاضرات مجدولة',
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
                          trailing: canManage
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
