class Subject {
  static const _unset = Object();

  const Subject({
    this.id,
    required this.subjectCode,
    required this.subjectName,
    required this.creditHours,
    this.department,
    this.isActive = true,
  });

  final int? id;
  final String subjectCode;
  final String subjectName;
  final int creditHours;
  final String? department;
  final bool isActive;

  factory Subject.fromMap(Map<String, Object?> map) => Subject(
    id: map['id'] as int?,
    subjectCode: map['subject_code'] as String,
    subjectName: map['subject_name'] as String,
    creditHours: map['credit_hours'] as int,
    department: map['department'] as String?,
    isActive: (map['is_active'] as int? ?? 1) == 1,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'subject_code': subjectCode,
    'subject_name': subjectName,
    'credit_hours': creditHours,
    'department': department,
    'is_active': isActive ? 1 : 0,
  };

  Subject copyWith({
    Object? id = _unset,
    Object? subjectCode = _unset,
    Object? subjectName = _unset,
    Object? creditHours = _unset,
    Object? department = _unset,
    Object? isActive = _unset,
  }) => Subject(
    id: identical(id, _unset) ? this.id : id as int?,
    subjectCode: identical(subjectCode, _unset)
        ? this.subjectCode
        : subjectCode as String,
    subjectName: identical(subjectName, _unset)
        ? this.subjectName
        : subjectName as String,
    creditHours: identical(creditHours, _unset)
        ? this.creditHours
        : creditHours as int,
    department: identical(department, _unset)
        ? this.department
        : department as String?,
    isActive: identical(isActive, _unset) ? this.isActive : isActive as bool,
  );
}
