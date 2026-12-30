import 'package:flutter/material.dart';

import '../../models/section.dart';
import '../../widgets/responsive_content.dart';

class SectionDetailsScreen extends StatelessWidget {
  const SectionDetailsScreen({super.key, required this.section});

  final Section section;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الشعبة')),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.class_outlined)),
                title: Text(section.displayName),
                subtitle: Text(
                  '${section.subjectCode ?? 'رمز المادة غير محدد'}'
                  ' • ${section.semester} ${section.academicYear}',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _DetailTile(
              label: 'المادة',
              value: section.subjectName ?? 'غير محددة',
            ),
            _DetailTile(
              label: 'رمز المادة',
              value: section.subjectCode ?? 'غير محدد',
            ),
            _DetailTile(label: 'رقم الشعبة', value: section.sectionNumber),
            _DetailTile(label: 'الفصل الدراسي', value: section.semester),
            _DetailTile(label: 'العام الأكاديمي', value: section.academicYear),
            _DetailTile(
              label: 'المدرّس',
              value: section.instructorName ?? 'غير محدد',
            ),
            _DetailTile(
              label: 'الطلاب المسجّلون',
              value: section.enrolledCount.toString(),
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
