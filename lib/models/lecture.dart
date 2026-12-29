/// Row of the `lectures` table, optionally joined with section information.
class Lecture {
  const Lecture({
    this.id,
    required this.sectionId,
    required this.lectureDate,
    required this.startTime,
    required this.endTime,
    this.topic,
    this.status = scheduledStatus,
    this.createdAt,
    this.subjectId,
    this.subjectName,
    this.sectionNumber,
    this.semester,
    this.academicYear,
    this.instructorName,
  });

  static const String scheduledStatus = 'scheduled';
  static const String completedStatus = 'completed';
  static const String cancelledStatus = 'cancelled';

  final int? id;
  final int sectionId;
  final String lectureDate;
  final String startTime;
  final String endTime;
  final String? topic;
  final String status;
  final String? createdAt;

  // Joined display fields. They are not stored in `lectures`.
  final int? subjectId;
  final String? subjectName;
  final String? sectionNumber;
  final String? semester;
  final String? academicYear;
  final String? instructorName;

  bool get isCancelled => status == cancelledStatus;
  bool get isScheduled => status == scheduledStatus;

  factory Lecture.fromMap(Map<String, Object?> map) => Lecture(
        id: map['id'] as int?,
        sectionId: map['section_id'] as int,
        lectureDate: map['lecture_date'] as String,
        startTime: map['start_time'] as String,
        endTime: map['end_time'] as String,
        topic: map['topic'] as String?,
        status: map['status'] as String? ?? scheduledStatus,
        createdAt: map['created_at'] as String?,
        subjectId: map['subject_id'] as int?,
        subjectName: map['subject_name'] as String?,
        sectionNumber: map['section_number'] as String?,
        semester: map['semester'] as String?,
        academicYear: map['academic_year'] as String?,
        instructorName: map['instructor_name'] as String?,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'section_id': sectionId,
        'lecture_date': lectureDate,
        'start_time': startTime,
        'end_time': endTime,
        'topic': topic,
        'status': status,
        if (createdAt != null) 'created_at': createdAt,
      };

  Lecture copyWith({
    int? sectionId,
    String? lectureDate,
    String? startTime,
    String? endTime,
    String? topic,
    String? status,
    int? subjectId,
  }) =>
      Lecture(
        id: id,
        sectionId: sectionId ?? this.sectionId,
        lectureDate: lectureDate ?? this.lectureDate,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        topic: topic ?? this.topic,
        status: status ?? this.status,
        createdAt: createdAt,
        subjectId: subjectId ?? this.subjectId,
        subjectName: subjectName,
        sectionNumber: sectionNumber,
        semester: semester,
        academicYear: academicYear,
        instructorName: instructorName,
      );
}

/// One choice in a filter drop-down (a subject or an instructor).
class FilterOption {
  const FilterOption(this.id, this.label);

  final int id;
  final String label;
}

/// Choices offered by the lectures screen filters (FR19).
class LectureFilterOptions {
  const LectureFilterOptions({
    this.subjects = const [],
    this.instructors = const [],
  });

  final List<FilterOption> subjects;
  final List<FilterOption> instructors;
}
