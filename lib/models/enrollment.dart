/// Row of the `enrollments` table, optionally joined with student details.
class Enrollment {
  const Enrollment({
    this.id,
    required this.studentId,
    required this.sectionId,
    this.enrolledAt,
    this.status = activeStatus,
    this.studentNumber,
    this.studentName,
    this.studentEmail,
  });

  static const String activeStatus = 'active';
  static const String withdrawnStatus = 'withdrawn';

  final int? id;
  final int studentId;
  final int sectionId;
  final String? enrolledAt;
  final String status;

  // Joined display fields. They are not columns in `enrollments`.
  final String? studentNumber;
  final String? studentName;
  final String? studentEmail;

  bool get isActive => status == activeStatus;

  factory Enrollment.fromMap(Map<String, Object?> map) => Enrollment(
        id: map['id'] as int?,
        studentId: map['student_id'] as int,
        sectionId: map['section_id'] as int,
        enrolledAt: map['enrolled_at'] as String?,
        status: map['status'] as String? ?? activeStatus,
        studentNumber: map['student_number'] as String?,
        studentName: map['student_name'] as String?,
        studentEmail: map['student_email'] as String?,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'student_id': studentId,
        'section_id': sectionId,
        if (enrolledAt != null) 'enrolled_at': enrolledAt,
        'status': status,
      };

  Enrollment copyWith({String? status, String? enrolledAt}) => Enrollment(
        id: id,
        studentId: studentId,
        sectionId: sectionId,
        enrolledAt: enrolledAt ?? this.enrolledAt,
        status: status ?? this.status,
        studentNumber: studentNumber,
        studentName: studentName,
        studentEmail: studentEmail,
      );
}
