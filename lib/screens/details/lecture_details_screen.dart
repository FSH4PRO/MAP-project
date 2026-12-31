import 'package:flutter/material.dart';

import '../../models/lecture.dart';
import '../../widgets/responsive_content.dart';

class LectureDetailsScreen extends StatelessWidget {
  const LectureDetailsScreen({super.key, required this.lecture});

  final Lecture lecture;

  String get _status => switch (lecture.status) {
    Lecture.cancelledStatus => 'ملغاة',
    Lecture.completedStatus => 'منتهية',
    _ => 'مجدولة',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل المحاضرة')),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Icon(
                    lecture.isCancelled ? Icons.event_busy : Icons.event,
                  ),
                ),
                title: Text(lecture.subjectName ?? 'مادة غير محددة'),
                subtitle: Text('شعبة ${lecture.sectionNumber ?? 'غير محددة'}'),
              ),
            ),
            const SizedBox(height: 12),
            _DetailTile(
              label: 'المادة',
              value: lecture.subjectName ?? 'غير محددة',
            ),
            _DetailTile(
              label: 'رقم الشعبة',
              value: lecture.sectionNumber ?? 'غير محدد',
            ),
            _DetailTile(
              label: 'الفصل الدراسي',
              value: lecture.semester ?? 'غير محدد',
            ),
            _DetailTile(
              label: 'العام الأكاديمي',
              value: lecture.academicYear ?? 'غير محدد',
            ),
            _DetailTile(
              label: 'المدرّس',
              value: lecture.instructorName ?? 'غير محدد',
            ),
            _DetailTile(label: 'التاريخ', value: lecture.lectureDate),
            _DetailTile(
              label: 'الوقت',
              value: '${lecture.startTime} - ${lecture.endTime}',
            ),
            _DetailTile(label: 'الحالة', value: _status),
            _DetailTile(
              label: 'موضوع المحاضرة',
              value: lecture.topic?.isNotEmpty == true
                  ? lecture.topic!
                  : 'غير محدد',
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(title: Text(label), subtitle: Text(value)),
  );
}
