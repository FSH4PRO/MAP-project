/// Row of the `sections` table, with optional joined display fields.
class Section {
  const Section({
    this.id,
    required this.subjectId,
    required this.instructorId,
    required this.sectionNumber,
    required this.semester,
    required this.academicYear,
    this.subjectCode,
    this.subjectName,
    this.instructorName,
  });

  final int? id;
  final int subjectId;
  final int instructorId;
  final String sectionNumber;
  final String semester;
  final String academicYear;

  // These fields are returned by SectionDao's joined SELECT, not stored here.
  final String? subjectCode;
  final String? subjectName;
  final String? instructorName;

  factory Section.fromMap(Map<String, Object?> map) => Section(
        id: map['id'] as int?,
        subjectId: map['subject_id'] as int,
        instructorId: map['instructor_id'] as int,
        sectionNumber: map['section_number'] as String,
        semester: map['semester'] as String,
        academicYear: map['academic_year'] as String,
        subjectCode: map['subject_code'] as String?,
        subjectName: map['subject_name'] as String?,
        instructorName: map['instructor_name'] as String?,
      );

  /// Only database columns are written. Joined labels are read-only.
  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'subject_id': subjectId,
        'instructor_id': instructorId,
        'section_number': sectionNumber,
        'semester': semester,
        'academic_year': academicYear,
      };

  Section copyWith({
    int? id,
    int? subjectId,
    int? instructorId,
    String? sectionNumber,
    String? semester,
    String? academicYear,
  }) =>
      Section(
        id: id ?? this.id,
        subjectId: subjectId ?? this.subjectId,
        instructorId: instructorId ?? this.instructorId,
        sectionNumber: sectionNumber ?? this.sectionNumber,
        semester: semester ?? this.semester,
        academicYear: academicYear ?? this.academicYear,
        subjectCode: subjectCode,
        subjectName: subjectName,
        instructorName: instructorName,
      );

  String get displayName =>
      '${subjectName ?? 'مادة غير معروفة'} - شعبة $sectionNumber';
}
