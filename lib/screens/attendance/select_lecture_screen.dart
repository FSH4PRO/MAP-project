import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../models/lecture.dart';
import '../../providers/lecture_provider.dart';
import '../../utils/app_strings.dart';
import '../../utils/arabic_text.dart';
import '../../utils/date_helpers.dart';
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/status_view.dart';

class SelectLectureScreen extends StatefulWidget {
  const SelectLectureScreen({super.key});

  @override
  State<SelectLectureScreen> createState() => _SelectLectureScreenState();
}

class _SelectLectureScreenState extends State<SelectLectureScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LectureProvider>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(Lecture lecture) => Navigator.of(
    context,
  ).pushNamed(AppRoutes.takeAttendance, arguments: lecture);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LectureProvider>();
    final lectures = provider.lectures.where((lecture) {
      if (lecture.isCancelled) return false;
      final query = normalizeSearchText(_search.text);
      return query.isEmpty ||
          normalizeSearchText(
            '${lecture.subjectName} ${lecture.sectionNumber} '
            '${lecture.lectureDate} ${lecture.topic}',
          ).contains(query);
    }).toList();
    final status = provider.loading && provider.lectures.isEmpty
        ? LoadStatus.loading
        : provider.error != null && provider.lectures.isEmpty
        ? LoadStatus.error
        : lectures.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.takeAttendance),
        actions: [
          ...AppBarActions.of(context),
          IconButton(
            tooltip: AppStrings.refreshLectures,
            onPressed: provider.loading ? null : () => provider.load(),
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
                hintText: AppStrings.searchSubjectSectionDateTopic,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: StatusView(
                status: status,
                emptyMessage: AppStrings.noEligibleLectures,
                errorMessage: provider.error,
                onRetry: () => provider.load(),
                child: ListView.separated(
                  itemCount: lectures.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final lecture = lectures[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: const CircleAvatar(
                          child: Icon(Icons.event_available),
                        ),
                        title: Text(
                          '${lecture.subjectName ?? AppStrings.subject} · ${AppStrings.section} ${lecture.sectionNumber ?? ''}',
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${formatArabicDate(lecture.lectureDate)}  ${lecture.startTime}–${lecture.endTime}'
                            '${lecture.topic?.isNotEmpty == true ? '\n${lecture.topic}' : ''}',
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () => _open(lecture),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
