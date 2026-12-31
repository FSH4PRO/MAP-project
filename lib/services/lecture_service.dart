import 'package:sqflite/sqflite.dart' show DatabaseExecutor;

import '../config/permissions.dart';
import '../database/database_helper.dart';
import '../database/lecture_dao.dart';
import '../database/section_dao.dart';
import '../errors/app_exception.dart';
import '../models/enums.dart';
import '../models/lecture.dart';
import '../utils/date_helpers.dart';
import '../utils/validators.dart' as validators;
import 'session_context.dart';

/// FR18-FR22: create, view, update and cancel lectures.
class LectureService {
  LectureService({
    required LectureDao lectureDao,
    required SectionDao sectionDao,
    required DatabaseHelper db,
    required SessionContext session,
  }) : _lectures = lectureDao,
       _sections = sectionDao,
       _db = db,
       _session = session;

  final LectureDao _lectures;
  final SectionDao _sections;
  final DatabaseHelper _db;
  final SessionContext _session;

  /// FR19: the schedule, optionally filtered by date range, subject or
  /// instructor. An instructor always sees only his own lectures.
  Future<List<Lecture>> listLectures({
    String? query,
    String? dateFrom,
    String? dateTo,
    int? subjectId,
    int? instructorFilterId,
  }) async {
    _session.require(Permission.viewLectures);
    try {
      final ownInstructorId = _ownInstructorId();
      if (_session.role == UserRole.instructor && ownInstructorId == null) {
        return const [];
      }
      return await _lectures.findAll(
        query: query,
        instructorId: ownInstructorId ?? instructorFilterId,
        subjectId: subjectId,
        dateFrom: dateFrom,
        dateTo: dateTo,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Subjects / instructors that can be picked in the schedule filters.
  Future<LectureFilterOptions> filterOptions() async {
    _session.require(Permission.viewLectures);
    try {
      final ownInstructorId = _ownInstructorId();
      if (_session.role == UserRole.instructor && ownInstructorId == null) {
        return const LectureFilterOptions();
      }
      final subjects = await _lectures.findFilterSubjects(
        instructorId: ownInstructorId,
      );
      final instructors = ownInstructorId != null
          ? const <FilterOption>[]
          : await _lectures.findFilterInstructors();
      return LectureFilterOptions(subjects: subjects, instructors: instructors);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Dashboard (FR36): number of lectures scheduled for today.
  Future<int> countTodayLectures() async {
    _session.require(Permission.viewDashboard);
    try {
      final ownInstructorId = _ownInstructorId();
      if (_session.role == UserRole.instructor && ownInstructorId == null) {
        return 0;
      }
      return await _lectures.countByDate(
        DateHelpers.today(),
        instructorId: ownInstructorId,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// FR22: the single gate attendance code must pass before recording or
  /// editing attendance. Throws when the lecture does not exist, is
  /// cancelled, or belongs to another instructor's section.
  Future<Lecture> getLectureForAttendance(int lectureId) async {
    if (!_session.can(Permission.recordAttendance) &&
        !_session.can(Permission.editAttendance)) {
      _session.require(Permission.recordAttendance);
    }

    try {
      final lecture = await _lectures.findById(lectureId);
      if (lecture == null) {
        throw const NotFoundException('المحاضرة غير موجودة');
      }

      if (lecture.isCancelled) {
        throw const ValidationException('لا يمكن تسجيل الحضور في محاضرة ملغاة');
      }
      final section = await _sections.findById(lecture.sectionId);
      if (section == null) {
        throw const NotFoundException('شعبة المحاضرة غير موجودة');
      }
      _session.requireOwnSection(section.instructorId);
      if (_startsInFuture(lecture)) {
        throw const ValidationException(
          'لا يمكن تسجيل الحضور قبل بدء المحاضرة',
        );
      }
      return lecture;
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Stable Student 4 contract name for the FR22 lecture guard.
  Future<Lecture> assertAttendanceAllowed(int lectureId) =>
      getLectureForAttendance(lectureId);

  /// Marks a lecture as completed (called after its attendance is saved).
  Future<void> markCompleted(int lectureId) async {
    final lecture = await getLectureForAttendance(lectureId);
    if (lecture.status == Lecture.completedStatus) return;
    try {
      await _lectures.setStatus(lectureId, Lecture.completedStatus);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<Lecture> createLecture({
    required int sectionId,
    required String lectureDate,
    required String startTime,
    required String endTime,
    String? topic,
  }) async {
    _session.require(Permission.manageLectures);
    _validate(
      sectionId: sectionId,
      lectureDate: lectureDate,
      startTime: startTime,
      endTime: endTime,
    );

    final lecture = Lecture(
      sectionId: sectionId,
      lectureDate: lectureDate.trim(),
      startTime: startTime.trim(),
      endTime: endTime.trim(),
      topic: validators.blankToNull(topic),
    );
    _validateTopic(lecture.topic);

    try {
      return await _db.runInTransaction<Lecture>((txn) async {
        final section = await _sections.findById(sectionId, executor: txn);
        if (section == null) {
          throw const NotFoundException('الشعبة المحددة غير موجودة');
        }
        _session.requireLectureScope(section.instructorId);
        await _ensureNoConflict(lecture, section.instructorId, txn);
        final id = await _lectures.insert(lecture, executor: txn);
        return (await _lectures.findById(id, executor: txn))!;
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<Lecture> updateLecture({
    required int id,
    required int sectionId,
    required String lectureDate,
    required String startTime,
    required String endTime,
    String? topic,
  }) async {
    _session.require(Permission.manageLectures);
    _validate(
      sectionId: sectionId,
      lectureDate: lectureDate,
      startTime: startTime,
      endTime: endTime,
    );

    final current = await _lectures.findById(id);
    if (current == null) {
      throw const NotFoundException('المحاضرة غير موجودة');
    }
    if (current.isCancelled) {
      throw const ValidationException('لا يمكن تعديل محاضرة ملغاة');
    }
    if (current.sectionId != sectionId && await _lectures.hasAttendance(id)) {
      throw const ValidationException(
        'لا يمكن تغيير شعبة محاضرة تم تسجيل الحضور فيها',
      );
    }

    final updated = Lecture(
      id: id,
      sectionId: sectionId,
      lectureDate: lectureDate.trim(),
      startTime: startTime.trim(),
      endTime: endTime.trim(),
      topic: validators.blankToNull(topic),
      status: current.status,
      createdAt: current.createdAt,
    );
    _validateTopic(updated.topic);
    final timeChanged =
        current.sectionId != updated.sectionId ||
        current.lectureDate != updated.lectureDate ||
        current.startTime != updated.startTime ||
        current.endTime != updated.endTime;

    try {
      return await _db.runInTransaction<Lecture>((txn) async {
        final section = await _sections.findById(sectionId, executor: txn);
        if (section == null) {
          throw const NotFoundException('الشعبة المحددة غير موجودة');
        }
        // The caller must own the section the lecture is in now AND the one it
        // moves to, otherwise a lecture could be taken from a colleague.
        final oldSection = await _sections.findById(
          current.sectionId,
          executor: txn,
        );
        if (oldSection == null) {
          throw const NotFoundException('شعبة المحاضرة غير موجودة');
        }
        _session.requireLectureScope(oldSection.instructorId);
        _session.requireLectureScope(section.instructorId);
        if (timeChanged) {
          if (_startsInFuture(updated) &&
              await _lectures.hasAttendance(id, executor: txn)) {
            throw const ValidationException(
              'لا يمكن نقل محاضرة سُجّل حضورها إلى موعد قادم',
            );
          }
          await _ensureNoConflict(updated, section.instructorId, txn);
        }
        await _lectures.update(updated, executor: txn);
        return (await _lectures.findById(id, executor: txn)) ?? updated;
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// FR21: keep the lecture row and mark it cancelled; attendance history is
  /// not deleted and the cancelled lecture cannot be selected for attendance.
  Future<void> cancelLecture(int lectureId) async {
    _session.require(Permission.manageLectures);
    final current = await _lectures.findById(lectureId);
    if (current == null) {
      throw const NotFoundException('المحاضرة غير موجودة');
    }
    if (current.isCancelled) return;

    try {
      final section = await _sections.findById(current.sectionId);
      if (section == null) {
        throw const NotFoundException('شعبة المحاضرة غير موجودة');
      }
      _session.requireLectureScope(section.instructorId);
      await _lectures.setStatus(lectureId, Lecture.cancelledStatus);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// FR21: restore a cancelled lecture. Restore to completed when attendance
  /// history exists, otherwise scheduled.
  Future<void> restoreLecture(int lectureId) async {
    _session.require(Permission.manageLectures);
    final current = await _lectures.findById(lectureId);
    if (current == null) {
      throw const NotFoundException('المحاضرة غير موجودة');
    }
    if (!current.isCancelled) return;

    try {
      await _db.runInTransaction<void>((txn) async {
        final section = await _sections.findById(
          current.sectionId,
          executor: txn,
        );
        if (section == null) {
          throw const NotFoundException('شعبة المحاضرة غير موجودة');
        }
        _session.requireLectureScope(section.instructorId);
        // The slot may have been reused while the lecture was cancelled.
        await _ensureNoConflict(current, section.instructorId, txn);
        final status = await _lectures.hasAttendance(lectureId, executor: txn)
            ? Lecture.completedStatus
            : Lecture.scheduledStatus;
        await _lectures.setStatus(lectureId, status, executor: txn);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Rejects a slot that overlaps another lecture of the same section or of
  /// the same instructor. Back-to-back lectures are allowed.
  Future<void> _ensureNoConflict(
    Lecture lecture,
    int instructorId,
    DatabaseExecutor txn,
  ) async {
    if (await _lectures.hasTimeConflict(
      sectionId: lecture.sectionId,
      lectureDate: lecture.lectureDate,
      startTime: lecture.startTime,
      endTime: lecture.endTime,
      excludeLectureId: lecture.id,
      executor: txn,
    )) {
      throw const ConflictException('توجد محاضرة أخرى للشعبة في هذا الوقت');
    }
    if (await _lectures.hasInstructorTimeConflict(
      instructorId: instructorId,
      lectureDate: lecture.lectureDate,
      startTime: lecture.startTime,
      endTime: lecture.endTime,
      excludeLectureId: lecture.id,
      executor: txn,
    )) {
      throw const ConflictException('المدرّس لديه محاضرة أخرى في هذا الوقت');
    }
  }

  bool _startsInFuture(Lecture lecture) => DateTime.parse(
    '${lecture.lectureDate} ${lecture.startTime}',
  ).isAfter(DateTime.now());

  void _validateTopic(String? topic) {
    final error = validators.maxLength(topic, 500, 'موضوع المحاضرة');
    if (error != null) throw ValidationException(error);
  }

  /// The logged-in instructor's id, or null for every other role.
  int? _ownInstructorId() =>
      _session.role == UserRole.instructor ? _session.instructorId : null;

  void _validate({
    required int sectionId,
    required String lectureDate,
    required String startTime,
    required String endTime,
  }) {
    final date = lectureDate.trim();
    final start = startTime.trim();
    final end = endTime.trim();

    final dateValue = DateTime.tryParse(date);
    if (date.length != 10 ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        dateValue == null ||
        dateValue.toIso8601String().substring(0, 10) != date) {
      throw const ValidationException('تاريخ المحاضرة غير صالح');
    }

    final timePattern = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');
    if (!timePattern.hasMatch(start) || !timePattern.hasMatch(end)) {
      throw const ValidationException(
        'أدخل الوقت بصيغة صحيحة مثل 09:30 أو 14:15',
      );
    }
    if (start.compareTo(end) >= 0) {
      throw const ValidationException(
        'وقت نهاية المحاضرة يجب أن يكون بعد بدايتها',
      );
    }

    final error = validators.positiveInt(sectionId, 'الشعبة');
    if (error != null) throw ValidationException(error);
  }
}
