import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/attendance.dart';
import '../../models/lecture.dart';
import '../../models/student.dart';
import '../../providers/attendance_provider.dart';
import '../../utils/app_strings.dart';
import '../../utils/date_helpers.dart';
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/responsive_content.dart';
import '../../widgets/status_view.dart';

class TakeAttendanceScreen extends StatefulWidget {
  const TakeAttendanceScreen({super.key, required this.lecture});

  final Lecture lecture;

  @override
  State<TakeAttendanceScreen> createState() => _TakeAttendanceScreenState();
}

class _TakeAttendanceScreenState extends State<TakeAttendanceScreen> {
  final Map<int, String> _statuses = {};
  bool _initializedStatuses = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AttendanceProvider>().loadRoster(widget.lecture.id!);
      }
    });
  }

  @override
  void didUpdateWidget(covariant TakeAttendanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lecture.id == widget.lecture.id) return;

    _statuses.clear();
    _initializedStatuses = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AttendanceProvider>().loadRoster(widget.lecture.id!);
      }
    });
  }

  void _syncExisting(List<Attendance> records) {
    if (_initializedStatuses) return;
    for (final record in records) {
      _statuses[record.studentId] = record.attendanceStatus;
    }
    _initializedStatuses = true;
  }

  Future<void> _save(AttendanceProvider provider) async {
    final lectureId = widget.lecture.id!;
    if (provider.rosterLectureId != lectureId ||
        !provider.rosterLoaded ||
        provider.loading ||
        provider.busy ||
        provider.error != null ||
        provider.roster.isEmpty) {
      return;
    }

    final entries = provider.roster
        .where((student) => student.id != null)
        .map(
          (student) => Attendance(
            lectureId: lectureId,
            studentId: student.id!,
            attendanceStatus: _statuses[student.id]!,
          ),
        )
        .toList();
    final saved = await provider.saveLectureAttendance(entries);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? AppStrings.attendanceSaved
              : provider.error ?? AppStrings.attendanceSaveFailed,
        ),
      ),
    );
  }

  int _count(String status, List<Student> students) =>
      students.where((student) => _statuses[student.id] == status).length;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    final rosterLoadedForLecture =
        provider.rosterLectureId == widget.lecture.id && provider.rosterLoaded;
    if (rosterLoadedForLecture && !_initializedStatuses) {
      _syncExisting(provider.attendance);
      _initializedStatuses = true;
    }
    final roster = rosterLoadedForLecture ? provider.roster : const <Student>[];
    final currentLectureFailed =
        provider.rosterLectureId == widget.lecture.id &&
        !provider.loading &&
        !provider.rosterLoaded &&
        provider.error != null;
    final status = !rosterLoadedForLecture
        ? currentLectureFailed
              ? LoadStatus.error
              : LoadStatus.loading
        : roster.isEmpty
        ? LoadStatus.empty
        : LoadStatus.success;
    final canSave =
        rosterLoadedForLecture &&
        roster.isNotEmpty &&
        roster.every(
          (student) => student.id != null && _statuses.containsKey(student.id),
        ) &&
        !provider.loading &&
        !provider.busy &&
        provider.error == null;
    final present = _count('present', roster);
    final late = _count('late', roster);
    final absent = _count('absent', roster);
    final excused = _count('excused', roster);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.takeAttendance),
        actions: AppBarActions.of(context),
      ),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('take-attendance-save'),
        onPressed: canSave ? () => _save(provider) : null,
        icon: provider.busy || provider.loading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save_outlined),
        label: const Text(AppStrings.saveAttendance),
      ),
      body: ResponsiveContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.event),
                title: Text(
                  '${widget.lecture.subjectName ?? AppStrings.subject} · ${AppStrings.section} ${widget.lecture.sectionNumber ?? ''}',
                ),
                subtitle: Text(
                  '${formatArabicDate(widget.lecture.lectureDate)}  ${widget.lecture.startTime}–${widget.lecture.endTime}',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: !provider.busy
                      ? () => setState(() {
                          for (final student in roster) {
                            if (student.id != null) {
                              _statuses[student.id!] = 'present';
                            }
                          }
                        })
                      : null,
                  icon: const Icon(Icons.done_all),
                  label: const Text('الكل حاضر'),
                ),
                OutlinedButton.icon(
                  onPressed: !provider.busy
                      ? () => setState(() {
                          for (final student in roster) {
                            if (student.id != null) {
                              _statuses[student.id!] = 'absent';
                            }
                          }
                        })
                      : null,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('الكل غائب'),
                ),
                _CountChip(
                  label: AppStrings.present,
                  count: present,
                  icon: Icons.check_circle,
                ),
                _CountChip(
                  label: AppStrings.late,
                  count: late,
                  icon: Icons.schedule,
                ),
                _CountChip(
                  label: AppStrings.absent,
                  count: absent,
                  icon: Icons.cancel,
                ),
                _CountChip(
                  label: AppStrings.excused,
                  count: excused,
                  icon: Icons.info_outline,
                ),
                _CountChip(
                  label: AppStrings.total,
                  count: roster.length,
                  icon: Icons.groups,
                ),
              ],
            ),
            if (provider.error != null && roster.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  provider.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: StatusView(
                status: status,
                emptyMessage: AppStrings.noActiveEnrolledStudents,
                errorMessage: provider.error,
                onRetry: () => provider.loadRoster(widget.lecture.id!),
                child: ListView.separated(
                  itemCount: roster.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final student = roster[index];
                    return _StudentAttendanceTile(
                      student: student,
                      status: _statuses[student.id] ?? 'absent',
                      enabled: !provider.busy,
                      onChanged: (value) => setState(() {
                        _statuses[student.id!] = value;
                      }),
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

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.count,
    required this.icon,
  });
  final String label;
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, size: 18),
    label: Text('$label: ${formatArabicNumber(count)}'),
  );
}

class _StudentAttendanceTile extends StatelessWidget {
  const _StudentAttendanceTile({
    required this.student,
    required this.status,
    required this.enabled,
    required this.onChanged,
  });
  final Student student;
  final String status;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              child: Text(student.fullName.characters.first),
            ),
            title: Text(student.fullName),
            subtitle: Text(student.studentNumber),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text(AppStrings.present),
                avatar: const Icon(Icons.check, size: 18),
                selected: status == 'present',
                onSelected: enabled
                    ? (selected) => selected ? onChanged('present') : null
                    : null,
              ),
              ChoiceChip(
                label: const Text(AppStrings.late),
                avatar: const Icon(Icons.schedule, size: 18),
                selected: status == 'late',
                onSelected: enabled
                    ? (selected) => selected ? onChanged('late') : null
                    : null,
              ),
              ChoiceChip(
                label: const Text(AppStrings.absent),
                avatar: const Icon(Icons.close, size: 18),
                selected: status == 'absent',
                onSelected: enabled
                    ? (selected) => selected ? onChanged('absent') : null
                    : null,
              ),
              ChoiceChip(
                label: const Text(AppStrings.excused),
                avatar: const Icon(Icons.info_outline, size: 18),
                selected: status == 'excused',
                onSelected: enabled
                    ? (selected) => selected ? onChanged('excused') : null
                    : null,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
