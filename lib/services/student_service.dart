import '../config/permissions.dart';
import '../database/database_helper.dart';
import '../database/student_dao.dart';
import '../errors/app_exception.dart';
import '../models/enums.dart';
import '../models/student.dart';
import '../utils/arabic_text.dart';
import '../utils/validators.dart' as validators;
import 'session_context.dart';

class StudentService {
  StudentService({
    required StudentDao studentDao,
    required this._db,
    required this._session,
  }) : _students = studentDao;

  final StudentDao _students;
  final DatabaseHelper _db;
  final SessionContext _session;

  Future<List<Student>> listStudents({
    bool includeInactive = false,
    String? query,
  }) async {
    _session.require(Permission.viewStudents);
    final instructorId = _ownInstructorId();
    try {
      return await _students.search(
        query ?? '',
        includeInactive: includeInactive,
        instructorId: instructorId,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<List<StudentEnrollment>> listStudentEnrollments(int studentId) async {
    _session.require(Permission.viewStudents);
    final instructorId = _ownInstructorId();
    try {
      return await _students.findEnrollments(
        studentId,
        instructorId: instructorId,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<List<StudentAttendance>> listStudentAttendance(int studentId) async {
    _session.require(Permission.viewStudents);
    final instructorId = _ownInstructorId();
    try {
      return await _students.findAttendance(
        studentId,
        instructorId: instructorId,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// The instructor's id (to scope queries), or null for other roles.
  int? _ownInstructorId() {
    if (_session.role != UserRole.instructor) return null;
    final id = _session.instructorId;
    if (id == null) {
      throw const PermissionException('لا يوجد ارتباط مدرس بالحساب');
    }
    return id;
  }

  Future<Student> createStudent({
    required String studentNumber,
    required String fullName,
    String? email,
    String? phone,
    String? department,
    String? enrollmentYear,
    bool isActive = true,
  }) async {
    _session.require(Permission.manageStudents);

    final normalizedStudentNumber = normalizeNumericInput(studentNumber).trim();
    final normalizedYear = enrollmentYear == null
        ? null
        : normalizeNumericInput(enrollmentYear);
    final normalizedPhone = normalizeNumericInput(phone ?? '');

    String? error = validators.required(
      normalizedStudentNumber,
      'رقم الطالب مطلوب',
    );
    String? field = error == null ? null : 'studentNumber';
    if (error == null) {
      error = validators.studentNumber(normalizedStudentNumber);
      field = error == null ? null : 'studentNumber';
    }
    if (error == null) {
      error = validators.required(fullName, 'اسم الطالب مطلوب');
      field = error == null ? null : 'fullName';
    }
    if (error == null) {
      error = validators.maxLength(fullName, 100, 'اسم الطالب');
      field = error == null ? null : 'fullName';
    }
    if (error == null) {
      error = validators.email(email);
      field = error == null ? null : 'email';
    }
    if (error == null && (email?.trim().length ?? 0) > 254) {
      error = 'البريد الإلكتروني يجب ألا يتجاوز 254 حرفاً';
      field = 'email';
    }
    if (error == null) {
      error = validators.phone(normalizedPhone);
      field = error == null ? null : 'phone';
    }
    if (error == null) {
      error = validators.yearRange(normalizedYear);
      field = error == null ? null : 'enrollmentYear';
    }
    if (error == null && department != null) {
      error = validators.maxLength(department, 100, 'القسم');
      field = error == null ? null : 'department';
    }
    if (error != null) {
      throw ValidationException(error, field: field);
    }

    final sanitizedStudentNumber = normalizedStudentNumber;
    final cleanEmail = validators.blankToNull(email)?.trim();
    final cleanPhone = validators.blankToNull(normalizedPhone);
    final cleanedDepartment = validators.blankToNull(department)?.trim();
    final finalYear = normalizedYear == null || normalizedYear.trim().isEmpty
        ? null
        : int.tryParse(normalizedYear.trim());

    final student = Student(
      studentNumber: sanitizedStudentNumber,
      fullName: fullName.trim(),
      email: cleanEmail,
      phone: cleanPhone,
      department: cleanedDepartment,
      enrollmentYear: finalYear,
      isActive: isActive,
    );

    try {
      return await _db.runInTransaction<Student>((txn) async {
        final existingNumber = await _students.findByNumber(
          sanitizedStudentNumber,
          executor: txn,
        );
        if (existingNumber != null) {
          throw const ConflictException(
            'رقم الطالب مستخدم مسبقاً',
            field: 'studentNumber',
          );
        }
        if (cleanEmail != null) {
          final existingEmail = await _students.findByEmail(
            cleanEmail,
            executor: txn,
          );
          if (existingEmail != null) {
            throw const ConflictException(
              'البريد الإلكتروني مستخدم مسبقاً',
              field: 'email',
            );
          }
        }

        final id = await _students.insert(student, executor: txn);
        return student.copyWith(id: id);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<Student> updateStudent({
    required int id,
    required String studentNumber,
    required String fullName,
    String? email,
    String? phone,
    String? department,
    String? enrollmentYear,
    bool? isActive,
  }) async {
    _session.require(Permission.manageStudents);

    final normalizedStudentNumber = normalizeNumericInput(studentNumber).trim();
    final normalizedYear = enrollmentYear == null
        ? null
        : normalizeNumericInput(enrollmentYear);
    final normalizedPhone = normalizeNumericInput(phone ?? '');

    String? error = validators.required(
      normalizedStudentNumber,
      'رقم الطالب مطلوب',
    );
    String? field = error == null ? null : 'studentNumber';
    if (error == null) {
      error = validators.studentNumber(normalizedStudentNumber);
      field = error == null ? null : 'studentNumber';
    }
    if (error == null) {
      error = validators.required(fullName, 'اسم الطالب مطلوب');
      field = error == null ? null : 'fullName';
    }
    if (error == null) {
      error = validators.maxLength(fullName, 100, 'اسم الطالب');
      field = error == null ? null : 'fullName';
    }
    if (error == null) {
      error = validators.email(email);
      field = error == null ? null : 'email';
    }
    if (error == null && (email?.trim().length ?? 0) > 254) {
      error = 'البريد الإلكتروني يجب ألا يتجاوز 254 حرفاً';
      field = 'email';
    }
    if (error == null) {
      error = validators.phone(normalizedPhone);
      field = error == null ? null : 'phone';
    }
    if (error == null) {
      error = validators.yearRange(normalizedYear);
      field = error == null ? null : 'enrollmentYear';
    }
    if (error == null && department != null) {
      error = validators.maxLength(department, 100, 'القسم');
      field = error == null ? null : 'department';
    }
    if (error != null) {
      throw ValidationException(error, field: field);
    }

    final current = await _students.findById(id);
    if (current == null) {
      throw const NotFoundException('الطالب غير موجود');
    }

    final cleanEmail = validators.blankToNull(email)?.trim();
    final cleanPhone = validators.blankToNull(normalizedPhone);
    final cleanedDepartment = validators.blankToNull(department)?.trim();
    final cleanYear = normalizedYear == null || normalizedYear.trim().isEmpty
        ? null
        : int.tryParse(normalizedYear.trim());

    final updated = Student(
      id: current.id,
      studentNumber: normalizedStudentNumber,
      fullName: fullName.trim(),
      email: cleanEmail,
      phone: cleanPhone,
      department: cleanedDepartment,
      enrollmentYear: cleanYear,
      isActive: isActive ?? current.isActive,
      createdAt: current.createdAt,
    );

    try {
      return await _db.runInTransaction<Student>((txn) async {
        if (current.studentNumber.toLowerCase() !=
            updated.studentNumber.toLowerCase()) {
          final existing = await _students.findByNumber(
            updated.studentNumber,
            executor: txn,
          );
          if (existing != null && existing.id != id) {
            throw const ConflictException(
              'رقم الطالب مستخدم مسبقاً',
              field: 'studentNumber',
            );
          }
        }
        if (cleanEmail != null &&
            current.email?.toLowerCase() != cleanEmail.toLowerCase()) {
          final existingEmail = await _students.findByEmail(
            cleanEmail,
            excludeStudentId: id,
            executor: txn,
          );
          if (existingEmail != null) {
            throw const ConflictException(
              'البريد الإلكتروني مستخدم مسبقاً',
              field: 'email',
            );
          }
        }
        await _students.update(updated, executor: txn);
        return updated;
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<void> setActive(int studentId, bool active) async {
    _session.require(Permission.manageStudents);
    final existing = await _students.findById(studentId);
    if (existing == null) {
      throw const NotFoundException('الطالب غير موجود');
    }
    try {
      await _students.setActive(studentId, active);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<DeleteResult> deleteStudent(int studentId) async {
    _session.require(Permission.manageStudents);
    try {
      return await _db.runInTransaction<DeleteResult>((txn) async {
        final existing = await _students.findById(studentId, executor: txn);
        if (existing == null) {
          throw const NotFoundException('الطالب غير موجود');
        }
        final hasRows = await _students.hasRelatedRows(
          studentId,
          executor: txn,
        );
        if (hasRows) {
          await _students.setActive(studentId, false, executor: txn);
          return DeleteResult.deactivated;
        }
        await _students.deleteById(studentId, executor: txn);
        return DeleteResult.deleted;
      });
    } catch (e) {
      if (e is AppException) {
        rethrow;
      }
      throw DbErrors.translate(e);
    }
  }
}
