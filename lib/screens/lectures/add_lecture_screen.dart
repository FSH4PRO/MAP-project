import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/lecture.dart';
import '../../models/section.dart';
import '../../providers/lecture_provider.dart';
import '../../providers/section_provider.dart';
import '../../utils/validators.dart' as validators;
import '../../widgets/app_bar_actions.dart';
import '../../widgets/app_drawer.dart';

class AddLectureScreen extends StatefulWidget {
  const AddLectureScreen({super.key});

  @override
  State<AddLectureScreen> createState() => _AddLectureScreenState();
}

class _AddLectureScreenState extends State<AddLectureScreen> {
  final _formKey = GlobalKey<FormState>();
  final _date = TextEditingController();
  final _startTime = TextEditingController();
  final _endTime = TextEditingController();
  final _topic = TextEditingController();

  Lecture? _existing;
  int? _sectionId;
  bool _loaded = false;

  bool get _isEdit => _existing != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;

    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Lecture) {
      _existing = args;
      _sectionId = args.sectionId;
      _date.text = args.lectureDate;
      _startTime.text = args.startTime;
      _endTime.text = args.endTime;
      _topic.text = args.topic ?? '';
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<LectureProvider>().clearError();
      await context.read<SectionProvider>().load();
      if (!mounted) return;
      final sections = context.read<SectionProvider>().sections;
      if (_sectionId == null && sections.isNotEmpty) {
        setState(() => _sectionId = sections.first.id);
      }
    });
  }

  @override
  void dispose() {
    _date.dispose();
    _startTime.dispose();
    _endTime.dispose();
    _topic.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _selectDate() async {
    final initial = DateTime.tryParse(_date.text) ?? DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null) {
      setState(() => _date.text = _formatDate(selected));
    }
  }

  Future<void> _selectTime(TextEditingController controller) async {
    final pieces = controller.text.split(':');
    final initial = pieces.length == 2
        ? TimeOfDay(
            hour: int.tryParse(pieces[0]) ?? TimeOfDay.now().hour,
            minute: int.tryParse(pieces[1]) ?? 0,
          )
        : TimeOfDay.now();
    final selected = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (selected != null) {
      setState(() => controller.text = _formatTime(selected));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final sectionId = _sectionId;
    if (sectionId == null) return;

    final provider = context.read<LectureProvider>();
    final ok = _isEdit
        ? await provider.update(
            id: _existing!.id!,
            sectionId: sectionId,
            lectureDate: _date.text,
            startTime: _startTime.text,
            endTime: _endTime.text,
            topic: _topic.text,
          )
        : await provider.create(
            sectionId: sectionId,
            lectureDate: _date.text,
            startTime: _startTime.text,
            endTime: _endTime.text,
            topic: _topic.text,
          );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.error ?? 'تعذّر حفظ المحاضرة')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = context.watch<SectionProvider>().sections;
    final sectionProvider = context.watch<SectionProvider>();
    final lectureProvider = context.watch<LectureProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'تعديل المحاضرة' : 'إضافة محاضرة'),
        actions: AppBarActions.of(context),
      ),
      drawer: const AppDrawer(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<int>(
                    value: _sectionId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'الشعبة',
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
                    onChanged: lectureProvider.busy || sectionProvider.loading
                        ? null
                        : (value) => setState(() => _sectionId = value),
                    validator: (value) => value == null ? 'اختر الشعبة' : null,
                  ),
                  if (sections.isEmpty && !sectionProvider.loading) ...[
                    const SizedBox(height: 8),
                    Text(
                      'يجب إنشاء شعبة دراسية قبل إضافة محاضرة.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _date,
                    readOnly: true,
                    onTap: _selectDate,
                    validator: (value) =>
                        validators.required(value, 'تاريخ المحاضرة مطلوب'),
                    decoration: const InputDecoration(
                      labelText: 'تاريخ المحاضرة',
                      prefixIcon: Icon(Icons.calendar_today),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _startTime,
                    readOnly: true,
                    onTap: () => _selectTime(_startTime),
                    validator: (value) =>
                        validators.required(value, 'وقت البداية مطلوب'),
                    decoration: const InputDecoration(
                      labelText: 'وقت البداية',
                      prefixIcon: Icon(Icons.access_time),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _endTime,
                    readOnly: true,
                    onTap: () => _selectTime(_endTime),
                    validator: (value) =>
                        validators.required(value, 'وقت النهاية مطلوب'),
                    decoration: const InputDecoration(
                      labelText: 'وقت النهاية',
                      prefixIcon: Icon(Icons.access_time_filled),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _topic,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'موضوع المحاضرة (اختياري)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (lectureProvider.error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      lectureProvider.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: lectureProvider.busy || sections.isEmpty
                        ? null
                        : _submit,
                    child: lectureProvider.busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('حفظ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
