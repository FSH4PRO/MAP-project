import 'package:sqflite/sqflite.dart';

import '../config/permissions.dart';
import '../database/attendance_dao.dart';
import '../database/database_helper.dart';
import '../database/student_dao.dart';
import '../errors/app_exception.dart';
import '../models/attendance.dart';
import '../models/enums.dart';
import 'session_context.dart';

class AttendanceService {
  AttendanceService({
    required AttendanceDao attendanceDao,
    required StudentDao studentDao,
    required this._db,
    required this._session,
  }) : _attendance = attendanceDao,
       _students = studentDao;

  final AttendanceDao _attendance;
  final StudentDao _students;
  final DatabaseHelper _db;
  final SessionContext _session;

  static const Set<String> _validStatuses = {
    'present',
    'absent',
    'late',
    'excused',
  };

  Future<int> createAttendance(Attendance attendance) async {
    _session.require(Permission.recordAttendance);
    _validateAttendanceFields(attendance);

    try {
      return await _db.runInTransaction<int>((txn) async {
        final lectureSection = await _lectureSectionOrThrow(
          attendance.lectureId,
          executor: txn,
        );
        _authorizeSection(lectureSection);
        await _validateStudentEnrollment(
          attendance.studentId,
          lectureSection.sectionId,
          executor: txn,
        );

        return _attendance.insert(attendance.copyWith(id: null), executor: txn);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<Attendance?> getAttendanceById(int id) async {
    _session.require(Permission.viewAttendance);
    if (id <= 0) {
      throw const ValidationException('معرّف سجل الحضور غير صالح');
    }
    try {
      final attendance = await _attendance.findById(id);
      if (attendance == null) return null;

      final lectureSection = await _lectureSectionOrThrow(attendance.lectureId);
      _authorizeSection(lectureSection);
      return attendance;
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<List<Attendance>> getAttendanceByLecture(int lectureId) async {
    _session.require(Permission.viewAttendance);
    if (lectureId <= 0) {
      throw const ValidationException('معرّف المحاضرة غير صالح');
    }

    try {
      final lectureSection = await _lectureSectionOrThrow(lectureId);
      _authorizeSection(lectureSection);
      return await _attendance.findByLecture(lectureId);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<List<Attendance>> getAttendanceByStudent(int studentId) async {
    _session.require(Permission.viewAttendance);
    if (studentId <= 0) {
      throw const ValidationException('معرّف الطالب غير صالح');
    }

    try {
      final student = await _students.findById(studentId);
      if (student == null) {
        throw const NotFoundException('الطالب غير موجود');
      }

      if (_session.role == UserRole.instructor) {
        final instructorId = _session.instructorId;
        if (instructorId == null) {
          throw const PermissionException(
            'ليست لديك صلاحية لتنفيذ هذا الإجراء',
          );
        }

        final scopedRecords = await _attendance.findByStudentForInstructor(
          studentId,
          instructorId,
        );
        for (final record in scopedRecords) {
          _session.requireOwnSection(record.sectionInstructorId);
        }
        return scopedRecords.map((record) => record.attendance).toList();
      }

      return await _attendance.findByStudent(studentId);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<void> updateAttendance(Attendance attendance) async {
    _session.require(Permission.editAttendance);
    if (attendance.id == null || attendance.id! <= 0) {
      throw const ValidationException('معرّف سجل الحضور غير صالح');
    }
    _validateAttendanceFields(attendance);

    try {
      await _db.runInTransaction<void>((txn) async {
        final existing = await _attendance.findById(
          attendance.id!,
          executor: txn,
        );
        if (existing == null) {
          throw const NotFoundException('سجل الحضور غير موجود');
        }

        final existingLectureSection = await _lectureSectionOrThrow(
          existing.lectureId,
          executor: txn,
        );
        _authorizeSection(existingLectureSection);

        final targetLectureSection = await _lectureSectionOrThrow(
          attendance.lectureId,
          executor: txn,
        );
        _authorizeSection(targetLectureSection);
        await _validateStudentEnrollment(
          attendance.studentId,
          targetLectureSection.sectionId,
          executor: txn,
        );

        await _attendance.update(attendance, executor: txn);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<void> deleteAttendance(int id) async {
    _session.require(Permission.editAttendance);
    if (id <= 0) {
      throw const ValidationException('معرّف سجل الحضور غير صالح');
    }

    try {
      await _db.runInTransaction<void>((txn) async {
        final existing = await _attendance.findById(id, executor: txn);
        if (existing == null) {
          throw const NotFoundException('سجل الحضور غير موجود');
        }

        final lectureSection = await _lectureSectionOrThrow(
          existing.lectureId,
          executor: txn,
        );
        _authorizeSection(lectureSection);

        await _attendance.deleteById(id, executor: txn);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  void _validateAttendanceFields(Attendance attendance) {
    if (attendance.lectureId <= 0 || attendance.studentId <= 0) {
      throw const ValidationException(
        'معرّف المحاضرة والطالب يجب أن يكونا أكبر من صفر',
      );
    }
    if (!_validStatuses.contains(attendance.attendanceStatus)) {
      throw const ValidationException('حالة الحضور غير صالحة');
    }
  }

  Future<LectureSectionInfo> _lectureSectionOrThrow(
    int lectureId, {
    DatabaseExecutor? executor,
  }) async {
    final lectureSection = await _attendance.findLectureSectionInfo(
      lectureId,
      executor: executor,
    );
    if (lectureSection == null) {
      throw const NotFoundException('المحاضرة أو الشعبة غير موجودة');
    }
    return lectureSection;
  }

  void _authorizeSection(LectureSectionInfo lectureSection) {
    if (_session.role == UserRole.instructor) {
      _session.requireOwnSection(lectureSection.instructorId);
    }
  }

  Future<void> _validateStudentEnrollment(
    int studentId,
    int sectionId, {
    required DatabaseExecutor executor,
  }) async {
    final student = await _students.findById(studentId, executor: executor);
    if (student == null) {
      throw const NotFoundException('الطالب غير موجود');
    }

    final isEnrolled = await _attendance.hasActiveEnrollment(
      studentId,
      sectionId,
      executor: executor,
    );
    if (!isEnrolled) {
      throw const ValidationException('الطالب غير مسجل في شعبة المحاضرة');
    }
  }
}
