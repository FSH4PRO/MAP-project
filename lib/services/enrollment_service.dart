import 'package:sqflite/sqflite.dart' show DatabaseExecutor;

import '../config/permissions.dart';
import '../database/database_helper.dart';
import '../database/enrollment_dao.dart';
import '../database/section_dao.dart';
import '../database/student_dao.dart';
import '../errors/app_exception.dart';
import '../models/enrollment.dart';
import '../models/enums.dart';
import 'session_context.dart';

/// FR16-FR17: enroll students in a section and show its registered students.
class EnrollmentService {
  EnrollmentService({
    required EnrollmentDao enrollmentDao,
    required StudentDao studentDao,
    required SectionDao sectionDao,
    required DatabaseHelper db,
    required SessionContext session,
  }) : _enrollments = enrollmentDao,
       _students = studentDao,
       _sections = sectionDao,
       _db = db,
       _session = session;

  final EnrollmentDao _enrollments;
  final StudentDao _students;
  final SectionDao _sections;
  final DatabaseHelper _db;
  final SessionContext _session;

  Future<List<Enrollment>> listSectionEnrollments(int sectionId) async {
    _session.require(Permission.manageEnrollments);
    try {
      return await _enrollments.findForSection(sectionId);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Stable Student 4 contract for the active section roster.
  Future<List<Enrollment>> forSection(
    int sectionId, {
    bool includeWithdrawn = false,
  }) async {
    _session.require(Permission.viewAttendance);
    try {
      if (_session.role == UserRole.instructor) {
        final section = await _sections.findById(sectionId);
        if (section == null) {
          throw const NotFoundException('الشعبة غير موجودة');
        }
        _session.requireOwnSection(section.instructorId);
      }
      return await _enrollments.findForSectionRoster(
        sectionId,
        includeWithdrawn: includeWithdrawn,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Stable Student 2 contract for the student's enrollment details.
  Future<List<Enrollment>> forStudent(int studentId) async {
    _session.require(Permission.viewStudents);
    try {
      return await _enrollments.findForStudent(
        studentId,
        instructorId: _session.role == UserRole.instructor
            ? _session.instructorId ?? -1
            : null,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Creates a registration. If this student was previously withdrawn from
  /// the same section, the existing row is re-activated because the schema's
  /// UNIQUE(student_id, section_id) constraint allows only one row per pair.
  Future<Enrollment> enrollStudent({
    required int studentId,
    required int sectionId,
  }) async {
    _session.require(Permission.manageEnrollments);

    try {
      return await _db.runInTransaction<Enrollment>((txn) async {
        final student = await _students.findById(studentId, executor: txn);
        if (student == null) {
          throw const NotFoundException('الطالب غير موجود');
        }
        if (!student.isActive) {
          throw const ValidationException('لا يمكن تسجيل طالب حسابه معطّل');
        }

        final section = await _sections.findById(sectionId, executor: txn);
        if (section == null) {
          throw const NotFoundException('الشعبة غير موجودة');
        }

        await _ensureOneSectionPerSubject(studentId, sectionId, txn);

        final oldEnrollment = await _enrollments.findByStudentAndSection(
          studentId: studentId,
          sectionId: sectionId,
          executor: txn,
        );
        if (oldEnrollment != null) {
          if (oldEnrollment.status == Enrollment.activeStatus) {
            throw const ConflictException('الطالب مسجّل في هذه الشعبة مسبقاً');
          }
          await _enrollments.restore(oldEnrollment.id!, executor: txn);
          return (await _enrollments.findById(
            oldEnrollment.id!,
            executor: txn,
          ))!;
        }

        final id = await _enrollments.insert(
          Enrollment(studentId: studentId, sectionId: sectionId),
          executor: txn,
        );
        return (await _enrollments.findById(id, executor: txn))!;
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Withdrawal is a soft delete: the row remains for history and can be
  /// re-activated later without violating the schema's UNIQUE constraint.
  Future<void> withdrawEnrollment(int enrollmentId) async {
    _session.require(Permission.manageEnrollments);
    final current = await _enrollments.findById(enrollmentId);
    if (current == null) {
      throw const NotFoundException('سجل التسجيل غير موجود');
    }
    if (!current.isActive) return;

    try {
      await _enrollments.setStatus(enrollmentId, Enrollment.withdrawnStatus);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<void> restoreEnrollment(int enrollmentId) async {
    _session.require(Permission.manageEnrollments);
    final current = await _enrollments.findById(enrollmentId);
    if (current == null) {
      throw const NotFoundException('سجل التسجيل غير موجود');
    }
    if (current.isActive) return;

    try {
      await _db.runInTransaction<void>((txn) async {
        final student = await _students.findById(
          current.studentId,
          executor: txn,
        );
        if (student == null || !student.isActive) {
          throw const ValidationException(
            'لا يمكن إعادة تسجيل الطالب لأن حسابه غير موجود أو معطّل',
          );
        }
        final section = await _sections.findById(
          current.sectionId,
          executor: txn,
        );
        if (section == null) {
          throw const NotFoundException('الشعبة غير موجودة');
        }
        await _ensureOneSectionPerSubject(
          current.studentId,
          current.sectionId,
          txn,
        );
        await _enrollments.restore(enrollmentId, executor: txn);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<void> _ensureOneSectionPerSubject(
    int studentId,
    int sectionId,
    DatabaseExecutor txn,
  ) async {
    if (await _enrollments.hasSameSubjectEnrollment(
      studentId: studentId,
      sectionId: sectionId,
      executor: txn,
    )) {
      throw const ConflictException(
        'الطالب مسجّل في شعبة أخرى لهذه المادة في الفصل نفسه',
      );
    }
  }
}
