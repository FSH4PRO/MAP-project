import '../config/permissions.dart';
import '../database/database_helper.dart';
import '../database/lecture_dao.dart';
import '../database/section_dao.dart';
import '../errors/app_exception.dart';
import '../models/enums.dart';
import '../models/lecture.dart';
import '../utils/validators.dart' as validators;
import 'session_context.dart';

/// FR18-FR22: create, view, update and cancel lectures.
class LectureService {
  LectureService({
    required LectureDao lectureDao,
    required SectionDao sectionDao,
    required DatabaseHelper db,
    required SessionContext session,
  })  : _lectures = lectureDao,
        _sections = sectionDao,
        _db = db,
        _session = session;

  final LectureDao _lectures;
  final SectionDao _sections;
  final DatabaseHelper _db;
  final SessionContext _session;

  Future<List<Lecture>> listLectures({String? query}) async {
    _session.require(Permission.viewLectures);
    try {
      final instructorId = _session.role == UserRole.instructor
          ? _session.instructorId
          : null;
      if (_session.role == UserRole.instructor && instructorId == null) {
        return const [];
      }
      return await _lectures.findAll(
        query: query,
        instructorId: instructorId,
      );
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

    try {
      return await _db.runInTransaction<Lecture>((txn) async {
        final section = await _sections.findById(sectionId, executor: txn);
        if (section == null) {
          throw const NotFoundException('الشعبة المحددة غير موجودة');
        }
        final conflict = await _lectures.hasTimeConflict(
          sectionId: sectionId,
          lectureDate: lecture.lectureDate,
          startTime: lecture.startTime,
          endTime: lecture.endTime,
          executor: txn,
        );
        if (conflict) {
          throw const ConflictException(
            'يوجد محاضرة أخرى في الشعبة نفسها ضمن هذا الوقت',
          );
        }
        final instructorConflict = await _lectures.hasInstructorTimeConflict(
          instructorId: section.instructorId,
          lectureDate: lecture.lectureDate,
          startTime: lecture.startTime,
          endTime: lecture.endTime,
          executor: txn,
        );
        if (instructorConflict) {
          throw const ConflictException(
            'يوجد تعارض في جدول المدرّس ضمن هذا الوقت',
          );
        }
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

    try {
      return await _db.runInTransaction<Lecture>((txn) async {
        final section = await _sections.findById(sectionId, executor: txn);
        if (section == null) {
          throw const NotFoundException('الشعبة المحددة غير موجودة');
        }
        final conflict = await _lectures.hasTimeConflict(
          sectionId: sectionId,
          lectureDate: updated.lectureDate,
          startTime: updated.startTime,
          endTime: updated.endTime,
          excludeLectureId: id,
          executor: txn,
        );
        if (conflict) {
          throw const ConflictException(
            'يوجد محاضرة أخرى في الشعبة نفسها ضمن هذا الوقت',
          );
        }
        final instructorConflict = await _lectures.hasInstructorTimeConflict(
          instructorId: section.instructorId,
          lectureDate: updated.lectureDate,
          startTime: updated.startTime,
          endTime: updated.endTime,
          excludeLectureId: id,
          executor: txn,
        );
        if (instructorConflict) {
          throw const ConflictException(
            'يوجد تعارض في جدول المدرّس ضمن هذا الوقت',
          );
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
      await _lectures.setStatus(
        lectureId,
        Lecture.cancelledStatus,
      );
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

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
      throw const ValidationException('وقت نهاية المحاضرة يجب أن يكون بعد بدايتها');
    }

    final error = validators.positiveInt(sectionId, 'الشعبة');
    if (error != null) throw ValidationException(error);
  }
}
