import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/permissions.dart';
import '../../models/attendance.dart';
import '../../models/student.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/student_provider.dart';
import '../../services/session_context.dart';
import '../../utils/app_strings.dart';
import '../../utils/arabic_text.dart';
import '../../utils/date_helpers.dart';
import '../../utils/validators.dart' as validators;
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/status_view.dart';
import '../../widgets/responsive_content.dart';

enum _AttendanceFilter { lecture, student }

class AttendanceCrudScreen extends StatefulWidget {
  const AttendanceCrudScreen({super.key});

  @override
  State<AttendanceCrudScreen> createState() => _AttendanceCrudScreenState();
}

class _AttendanceCrudScreenState extends State<AttendanceCrudScreen> {
  final _lectureFormKey = GlobalKey<FormState>();
  final _lectureIdController = TextEditingController();
  final _searchController = TextEditingController();
  int? _selectedStudentId;
  String? _statusFilter;
  _AttendanceFilter? _activeFilter;
  int? _activeFilterId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StudentProvider>().load(includeInactive: true);
      }
    });
  }

  @override
  void dispose() {
    _lectureIdController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadByLecture() async {
    if (!_lectureFormKey.currentState!.validate()) return;
    final lectureId = int.parse(
      normalizeNumericInput(_lectureIdController.text).trim(),
    );
    _activeFilter = _AttendanceFilter.lecture;
    _activeFilterId = lectureId;
    await context.read<AttendanceProvider>().loadByLecture(lectureId);
  }

  Future<void> _loadByStudent() async {
    final studentId = _selectedStudentId;
    if (studentId == null) {
      _showMessage(AppStrings.chooseStudentFirst);
      return;
    }
    _activeFilter = _AttendanceFilter.student;
    _activeFilterId = studentId;
    await context.read<AttendanceProvider>().loadByStudent(studentId);
  }

  Future<void> _refresh() async {
    final filter = _activeFilter;
    final id = _activeFilterId;
    if (filter == null || id == null) return;

    final provider = context.read<AttendanceProvider>();
    if (filter == _AttendanceFilter.lecture) {
      await provider.loadByLecture(id);
    } else {
      await provider.loadByStudent(id);
    }
  }

  Future<void> _openForm({Attendance? attendance}) async {
    final students = context.read<StudentProvider>().students;
    if (students.isEmpty) {
      _showMessage(AppStrings.noStudentsAvailable);
      return;
    }

    final provider = context.read<AttendanceProvider>()..clearError();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AttendanceFormDialog(
        attendance: attendance,
        students: students,
        initialLectureId: _activeFilter == _AttendanceFilter.lecture
            ? _activeFilterId
            : null,
        initialStudentId: _activeFilter == _AttendanceFilter.student
            ? _activeFilterId
            : _selectedStudentId,
      ),
    );
    if (!mounted || saved != true) return;

    final successMessage = attendance == null
        ? AppStrings.attendanceRecorded
        : AppStrings.attendanceUpdated;
    final reloadError = provider.error;
    _showMessage(
      reloadError == null ? successMessage : '$successMessage\n$reloadError',
    );
  }

  Future<void> _deleteAttendance(Attendance attendance) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: AppStrings.deleteAttendance,
      message:
          '${AppStrings.confirmDeleteAttendance} ${formatArabicNumber(attendance.studentId)}؟',
      confirmText: AppStrings.delete,
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<AttendanceProvider>();
    final success = await provider.deleteAttendance(attendance.id!);
    if (!mounted) return;

    if (success) {
      final reloadError = provider.error;
      _showMessage(
        reloadError == null
            ? AppStrings.attendanceDeleted
            : 'تم حذف سجل الحضور\n$reloadError',
      );
    } else {
      _showMessage(provider.error ?? AppStrings.attendanceDeleteFailed);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _statusLabel(String status) => switch (status) {
    'present' => AppStrings.present,
    'absent' => AppStrings.absent,
    'late' => AppStrings.late,
    'excused' => AppStrings.excused,
    _ => status,
  };

  @override
  Widget build(BuildContext context) {
    final attendanceProvider = context.watch<AttendanceProvider>();
    final studentProvider = context.watch<StudentProvider>();
    final session = context.read<SessionContext>();
    final canRecord = session.can(Permission.recordAttendance);
    final canEdit = session.can(Permission.editAttendance);
    final students = studentProvider.students
        .where((student) => student.id != null)
        .toList();
    final studentsById = {for (final student in students) student.id!: student};
    final search = normalizeSearchText(_searchController.text);
    final visibleAttendance = attendanceProvider.attendance.where((record) {
      if (_statusFilter != null && record.attendanceStatus != _statusFilter) {
        return false;
      }
      if (search.isEmpty) return true;
      final student = studentsById[record.studentId];
      return normalizeSearchText(
        '${student?.fullName ?? ''} ${student?.studentNumber ?? ''} '
        '${record.lectureId} ${record.notes ?? ''} ${record.attendanceStatus}',
      ).contains(search);
    }).toList();

    final LoadStatus status;
    if (_activeFilter == null) {
      status = LoadStatus.idle;
    } else if (attendanceProvider.loading &&
        attendanceProvider.attendance.isEmpty) {
      status = LoadStatus.loading;
    } else if (attendanceProvider.error != null &&
        attendanceProvider.attendance.isEmpty) {
      status = LoadStatus.error;
    } else if (visibleAttendance.isEmpty) {
      status = LoadStatus.empty;
    } else {
      status = LoadStatus.success;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.attendanceManagement),
        actions: AppBarActions.of(context),
      ),
      floatingActionButton: canRecord
          ? FloatingActionButton.extended(
              onPressed: attendanceProvider.busy || studentProvider.loading
                  ? null
                  : () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text(AppStrings.recordAttendance),
            )
          : null,
      body: ResponsiveContent(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _buildFilters(students),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: AppStrings.searchStudentLectureNotes,
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: DropdownButton<String?>(
                        value: _statusFilter,
                        hint: const Text(AppStrings.anyStatus),
                        items: const [
                          DropdownMenuItem<String?>(
                            child: Text(AppStrings.anyStatus),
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
                        onChanged: (value) =>
                            setState(() => _statusFilter = value),
                      ),
                    ),
                  ],
                ),
                if (studentProvider.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      studentProvider.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (attendanceProvider.loading &&
                    attendanceProvider.attendance.isNotEmpty)
                  const LinearProgressIndicator(),
                Expanded(
                  child: StatusView(
                    status: status,
                    emptyMessage: AppStrings.noMatchingAttendance,
                    errorMessage: attendanceProvider.error,
                    onRetry: _refresh,
                    child: _activeFilter == null
                        ? const Center(
                            child: Text(AppStrings.enterLectureOrSelectStudent),
                          )
                        : RefreshIndicator(
                            onRefresh: _refresh,
                            child: ListView.separated(
                              padding: const EdgeInsets.only(
                                top: 8,
                                bottom: 80,
                              ),
                              itemCount: visibleAttendance.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, index) {
                                final record = visibleAttendance[index];
                                final student = studentsById[record.studentId];
                                return Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.event_available),
                                    title: Text(
                                      student?.fullName ??
                                          'الطالب ${record.studentId}',
                                    ),
                                    subtitle: Text(
                                      'المحاضرة ${record.lectureId}'
                                      ' • ${_statusLabel(record.attendanceStatus)}'
                                      '${record.recordedAt == null ? '' : ' • ${formatArabicDateTime(record.recordedAt!)}'}'
                                      '${record.notes?.isNotEmpty == true ? '\n${record.notes}' : ''}',
                                    ),
                                    isThreeLine:
                                        record.notes?.isNotEmpty == true,
                                    trailing: canEdit
                                        ? PopupMenuButton<String>(
                                            enabled: !attendanceProvider.busy,
                                            onSelected: (action) {
                                              if (action == 'edit') {
                                                _openForm(attendance: record);
                                              } else if (action == 'delete') {
                                                _deleteAttendance(record);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Text('تعديل'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'delete',
                                                child: Text('حذف'),
                                              ),
                                            ],
                                          )
                                        : Text(
                                            _statusLabel(
                                              record.attendanceStatus,
                                            ),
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
  }

  Widget _buildFilters(List<Student> students) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.attendanceHistory,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Form(
            key: _lectureFormKey,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final field = AppTextField(
                  label: AppStrings.lectureNumber,
                  controller: _lectureIdController,
                  keyboardType: TextInputType.number,
                  ltr: true,
                  validator: (value) =>
                      validators.positiveInt(value, 'رقم المحاضرة'),
                );
                final button = IconButton.filled(
                  tooltip: AppStrings.viewLectureAttendance,
                  onPressed: _loadByLecture,
                  icon: const Icon(Icons.search),
                );
                if (constraints.maxWidth < 420) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      field,
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: button,
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: field),
                    const SizedBox(width: 8),
                    button,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _selectedStudentId,
            decoration: const InputDecoration(labelText: AppStrings.student),
            items: students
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
            onChanged: (id) => setState(() => _selectedStudentId = id),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonalIcon(
              onPressed: _selectedStudentId == null ? null : _loadByStudent,
              icon: const Icon(Icons.person_search),
              label: const Text(AppStrings.viewStudentAttendance),
            ),
          ),
        ],
      ),
    ),
  );
}

class AttendanceFormDialog extends StatefulWidget {
  const AttendanceFormDialog({
    super.key,
    required this.students,
    this.attendance,
    this.initialLectureId,
    this.initialStudentId,
  });

  final List<Student> students;
  final Attendance? attendance;
  final int? initialLectureId;
  final int? initialStudentId;

  @override
  State<AttendanceFormDialog> createState() => _AttendanceFormDialogState();
}

class _AttendanceFormDialogState extends State<AttendanceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _lectureIdController;
  late final TextEditingController _notesController;
  late int? _studentId;
  late String _status;

  @override
  void initState() {
    super.initState();
    final attendance = widget.attendance;
    _lectureIdController = TextEditingController(
      text:
          attendance?.lectureId.toString() ??
          widget.initialLectureId?.toString() ??
          '',
    );
    _notesController = TextEditingController(text: attendance?.notes ?? '');
    _studentId = attendance?.studentId ?? widget.initialStudentId;
    _status = attendance?.attendanceStatus ?? 'present';
  }

  @override
  void dispose() {
    _lectureIdController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<AttendanceProvider>();
    final existing = widget.attendance;
    final session = context.read<SessionContext>();
    final attendance = Attendance(
      id: existing?.id,
      lectureId: int.parse(
        normalizeNumericInput(_lectureIdController.text).trim(),
      ),
      studentId: _studentId!,
      attendanceStatus: _status,
      notes: validators.blankToNull(_notesController.text),
      recordedBy: existing == null ? session.user?.id : existing.recordedBy,
      recordedAt: existing?.recordedAt,
    );

    final success = existing == null
        ? await provider.create(attendance)
        : await provider.update(attendance);
    if (!mounted || !success) return;
    Navigator.of(context).pop(true);
  }

  String? _studentValidator(int? value) => value == null ? 'اختر الطالب' : null;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    final isEdit = widget.attendance != null;

    return AlertDialog(
      title: Text(
        isEdit ? AppStrings.editAttendance : AppStrings.recordAttendance,
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                label: AppStrings.lectureNumber,
                controller: _lectureIdController,
                keyboardType: TextInputType.number,
                ltr: true,
                validator: (value) =>
                    validators.positiveInt(value, 'رقم المحاضرة'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _studentId,
                decoration: const InputDecoration(
                  labelText: AppStrings.student,
                ),
                items: widget.students
                    .where((student) => student.id != null)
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
                validator: _studentValidator,
                onChanged: provider.busy
                    ? null
                    : (id) => setState(() => _studentId = id),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: AppStrings.attendanceStatus,
                ),
                items: const [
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
                onChanged: provider.busy
                    ? null
                    : (status) {
                        if (status != null) setState(() => _status = status);
                      },
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: '${AppStrings.attendanceNotes} (${AppStrings.optional})',
                controller: _notesController,
                maxLines: 3,
              ),
              if (provider.error != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    provider.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: provider.busy ? null : () => Navigator.pop(context, false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: provider.busy ? null : _submit,
          child: Text(
            isEdit ? AppStrings.saveChanges : AppStrings.recordAttendance,
          ),
        ),
      ],
    );
  }
}
