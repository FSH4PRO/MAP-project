import 'package:sqflite/sqflite.dart';

import '../config/permissions.dart';
import '../database/attendance_dao.dart';
import '../database/database_helper.dart';
import '../database/student_dao.dart';
import '../errors/app_exception.dart';
import '../models/attendance.dart';
import '../models/enums.dart';
import '../models/student.dart';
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
        _ensureLectureOpen(lectureSection);
        _authorizeSection(lectureSection);
        await _validateStudentEnrollment(
          attendance.studentId,
          lectureSection.sectionId,
          executor: txn,
        );

        return _attendance.insert(
          attendance.copyWith(
            id: null,
            recordedBy: _session.user?.id,
            recordedAt: null,
          ),
          executor: txn,
        );
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<List<Student>> getEnrolledStudentsForLecture(int lectureId) async {
    _session.require(Permission.recordAttendance);
    if (lectureId <= 0) {
      throw const ValidationException(
        'Ù…Ø¹Ø±Ù‘Ù Ø§Ù„Ù…Ø­Ø§Ø¶Ø±Ø© ØºÙŠØ± ØµØ§Ù„Ø­',
      );
    }
    try {
      final lectureSection = await _lectureSectionOrThrow(lectureId);
      _ensureLectureOpen(lectureSection);
      _authorizeSection(lectureSection);
      return await _attendance.findActiveStudentsForLecture(lectureId);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Saves the whole lecture roster atomically. Existing rows are updated,
  /// while missing rows are inserted, so repeated submissions cannot duplicate.
  Future<void> saveLectureAttendance(List<Attendance> records) async {
    _session.require(Permission.recordAttendance);
    if (records.isEmpty) {
      throw const ValidationException(
        'Ø§Ø®ØªØ± Ø·Ù„Ø§Ø¨ Ù„ØªØ³Ø¬ÙŠÙ„ Ø§Ù„Ø­Ø¶ÙˆØ±',
      );
    }
    final lectureId = records.first.lectureId;
    if (records.any((record) => record.lectureId != lectureId)) {
      throw const ValidationException(
        'ÙŠØ¬Ø¨ Ø£Ù† ØªØ®Øµ Ø§Ù„Ø³Ø¬Ù„Ø§Øª Ù…Ø­Ø§Ø¶Ø±Ø© ÙˆØ§Ø­Ø¯Ø©',
      );
    }
    if (records.map((record) => record.studentId).toSet().length !=
        records.length) {
      throw const ValidationException(
        'Ø§Ù„Ø·Ø§Ù„Ø¨ Ù…ÙƒØ±Ø± ÙÙŠ Ø§Ù„Ø·Ù„Ø§Ø¨ Ø§Ù„Ù…Ø­Ø¯Ø¯ÙŠÙ†',
      );
    }
    for (final record in records) {
      _validateAttendanceFields(record);
    }
    try {
      await _db.runInTransaction<void>((txn) async {
        final lectureSection = await _lectureSectionOrThrow(
          lectureId,
          executor: txn,
        );
        _ensureLectureOpen(lectureSection);
        _authorizeSection(lectureSection);
        final activeRoster = await _attendance.findActiveStudentsForLecture(
          lectureId,
          executor: txn,
        );
        final rosterIds = activeRoster
            .where((student) => student.id != null)
            .map((student) => student.id!)
            .toSet();
        final recordIds = records.map((record) => record.studentId).toSet();
        if (rosterIds.length != recordIds.length ||
            !rosterIds.containsAll(recordIds)) {
          throw const ValidationException(
            'يجب تحديد حالة حضور جميع طلاب الشعبة المسجلين فقط',
          );
        }
        for (final record in records) {
          await _validateStudentEnrollment(
            record.studentId,
            lectureSection.sectionId,
            executor: txn,
          );
        }
        final existing = await _attendance.findByLecture(
          lectureId,
          executor: txn,
        );
        final byStudent = {for (final row in existing) row.studentId: row};
        for (final record in records) {
          final old = byStudent[record.studentId];
          if (old == null) {
            await _attendance.insert(
              record.copyWith(
                id: null,
                recordedBy: _session.user?.id,
                recordedAt: DateTime.now().toIso8601String(),
              ),
              executor: txn,
            );
          } else {
            await _attendance.update(
              record.copyWith(
                id: old.id,
                recordedBy: _session.user?.id,
                recordedAt: DateTime.now().toIso8601String(),
              ),
              executor: txn,
            );
          }
        }
        await _attendance.setLectureCompleted(lectureId, executor: txn);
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

  Future<List<Attendance>> getAttendanceHistory({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async {
    _session.require(Permission.viewAttendance);
    _validateFilter(filter);
    try {
      return await _attendance.findFiltered(
        filter,
        instructorId: _session.role == UserRole.instructor
            ? _requireInstructorId()
            : null,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<AttendanceStatistics> getAttendanceStatistics({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async {
    _session.require(Permission.viewAttendance);
    _validateFilter(filter);
    try {
      return await _attendance.statistics(
        filter,
        instructorId: _session.role == UserRole.instructor
            ? _requireInstructorId()
            : null,
      );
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
        _ensureLectureOpen(targetLectureSection);
        _authorizeSection(targetLectureSection);
        final attendanceAssignmentChanged =
            attendance.studentId != existing.studentId ||
            attendance.lectureId != existing.lectureId ||
            attendance.attendanceStatus != existing.attendanceStatus;
        if (attendanceAssignmentChanged) {
          await _validateStudentEnrollment(
            attendance.studentId,
            targetLectureSection.sectionId,
            executor: txn,
          );
        }

        await _attendance.update(
          attendance.copyWith(
            recordedBy: _session.user?.id,
            recordedAt: DateTime.now().toIso8601String(),
          ),
          executor: txn,
        );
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

  int _requireInstructorId() {
    final id = _session.instructorId;
    if (id == null) {
      throw const PermissionException(
        'Ù„Ø§ ÙŠÙˆØ¬Ø¯ Ø§Ø±ØªØ¨Ø§Ø· Ù…Ø¯Ø±Ø³ Ø¨Ø§Ù„Ø­Ø³Ø§Ø¨',
      );
    }
    return id;
  }

  void _ensureLectureOpen(LectureSectionInfo lectureSection) {
    if (lectureSection.lectureStatus == 'cancelled') {
      throw const ValidationException(
        'Ù„Ø§ ÙŠÙ…ÙƒÙ† ØªØ³Ø¬ÙŠÙ„ Ø§Ù„Ø­Ø¶ÙˆØ± Ù„Ù…Ø­Ø§Ø¶Ø±Ø© Ù…Ù„ØºØ§Ø©',
      );
    }
  }

  void _validateFilter(AttendanceFilter filter) {
    for (final id in [
      filter.lectureId,
      filter.studentId,
      filter.subjectId,
      filter.sectionId,
    ]) {
      if (id != null && id <= 0) {
        throw const ValidationException(
          'Ù…Ø¹Ø±Ù‘Ù Ø§Ù„ØªØµÙÙŠØ© ØºÙŠØ± ØµØ§Ù„Ø­',
        );
      }
    }
    if (filter.status != null && !_validStatuses.contains(filter.status)) {
      throw const ValidationException(
        'Ø­Ø§Ù„Ø© Ø§Ù„Ø­Ø¶ÙˆØ± ØºÙŠØ± ØµØ§Ù„Ø­Ø©',
      );
    }
    for (final date in [filter.fromDate, filter.toDate]) {
      if (date != null && !_isValidDate(date)) {
        throw const ValidationException(
          'ØªØ§Ø±ÙŠØ® Ø§Ù„ØªØµÙÙŠØ© ØºÙŠØ± ØµØ§Ù„Ø­',
        );
      }
    }
    if (filter.fromDate != null &&
        filter.toDate != null &&
        filter.fromDate!.compareTo(filter.toDate!) > 0) {
      throw const ValidationException(
        'Ù†Ø·Ø§Ù‚ Ø§Ù„ØªØ§Ø±ÙŠØ® ØºÙŠØ± ØµØ§Ù„Ø­',
      );
    }
  }

  bool _isValidDate(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final parsed = DateTime.tryParse(value);
    return parsed != null && parsed.toIso8601String().substring(0, 10) == value;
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

    if (!student.isActive) {
      throw const ValidationException('الطالب غير نشط ولا يمكن تسجيل حضوره');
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
