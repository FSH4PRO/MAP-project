import 'package:sqflite/sqflite.dart';

import '../config/permissions.dart';
import '../database/database_helper.dart';
import '../database/instructor_dao.dart';
import '../database/section_dao.dart';
import '../database/subject_dao.dart';
import '../errors/app_exception.dart';
import '../models/enums.dart';
import '../models/section.dart';
import '../utils/validators.dart' as validators;
import '../utils/arabic_text.dart';
import 'session_context.dart';

/// FR15: create, list, update and delete sections.
/// No Flutter imports; SQL remains inside the DAOs.
class SectionService {
  SectionService({
    required SectionDao sectionDao,
    required SubjectDao subjectDao,
    required InstructorDao instructorDao,
    required DatabaseHelper db,
    required SessionContext session,
  }) : _sections = sectionDao,
       _subjects = subjectDao,
       _instructors = instructorDao,
       _db = db,
       _session = session;

  final SectionDao _sections;
  final SubjectDao _subjects;
  final InstructorDao _instructors;
  final DatabaseHelper _db;
  final SessionContext _session;

  Future<List<Section>> listSections({String? query}) async {
    _session.require(Permission.manageSections);
    try {
      return await _sections.findAll(query: query);
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Sections the user may schedule lectures in (needs manageLectures, not
  /// manageSections, so instructors can use the lecture form).
  Future<List<Section>> listForLectureForm() async {
    _session.require(Permission.manageLectures);
    try {
      final all = await _sections.findAll();
      if (_session.role != UserRole.instructor) return all;
      return all
          .where((s) => s.instructorId == _session.instructorId)
          .toList();
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  /// Dashboard (FR36): total number of sections.
  Future<int> countSections() async {
    _session.require(Permission.viewDashboard);
    try {
      return await _sections.count();
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<Section> createSection({
    required int subjectId,
    required int instructorId,
    required String sectionNumber,
    required String semester,
    required String academicYear,
  }) async {
    _session.require(Permission.manageSections);
    final normalizedSectionNumber = normalizeNumericInput(sectionNumber).trim();
    final normalizedAcademicYear = normalizeNumericInput(academicYear).trim();
    _validate(
      subjectId: subjectId,
      instructorId: instructorId,
      sectionNumber: normalizedSectionNumber,
      semester: semester,
      academicYear: normalizedAcademicYear,
    );

    final section = Section(
      subjectId: subjectId,
      instructorId: instructorId,
      sectionNumber: normalizedSectionNumber,
      semester: semester.trim(),
      academicYear: normalizedAcademicYear,
    );

    try {
      return await _db.runInTransaction<Section>((txn) async {
        await _ensureReferencesAreActive(subjectId, instructorId, txn);
        final duplicate = await _sections.findByUniqueFields(
          subjectId: subjectId,
          sectionNumber: section.sectionNumber,
          semester: section.semester,
          academicYear: section.academicYear,
          executor: txn,
        );
        if (duplicate != null) {
          throw const ConflictException(
            'هذه الشعبة موجودة مسبقاً للمادة والفصل الدراسي المحددين',
          );
        }
        final id = await _sections.insert(section, executor: txn);
        return section.copyWith(id: id);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<Section> updateSection({
    required int id,
    required int subjectId,
    required int instructorId,
    required String sectionNumber,
    required String semester,
    required String academicYear,
  }) async {
    _session.require(Permission.manageSections);

    final current = await _sections.findById(id);
    if (current == null) {
      throw const NotFoundException('الشعبة غير موجودة');
    }
    final normalizedSectionNumber = normalizeNumericInput(sectionNumber).trim();
    final normalizedAcademicYear = normalizeNumericInput(academicYear).trim();
    _validate(
      subjectId: subjectId,
      instructorId: instructorId,
      sectionNumber: normalizedSectionNumber,
      semester: semester,
      academicYear: normalizedAcademicYear,
      currentSemester: current.semester,
      currentAcademicYear: current.academicYear,
    );

    final updated = Section(
      id: id,
      subjectId: subjectId,
      instructorId: instructorId,
      sectionNumber: normalizedSectionNumber,
      semester: semester.trim(),
      academicYear: normalizedAcademicYear,
    );

    try {
      return await _db.runInTransaction<Section>((txn) async {
        if (current.subjectId != subjectId &&
            await _sections.hasRelatedRows(id, executor: txn)) {
          throw const ValidationException(
            'لا يمكن تغيير المادة بعد ربط الشعبة بتسجيلات أو محاضرات',
          );
        }
        await _ensureReferencesAreActive(subjectId, instructorId, txn);
        final duplicate = await _sections.findByUniqueFields(
          subjectId: subjectId,
          sectionNumber: updated.sectionNumber,
          semester: updated.semester,
          academicYear: updated.academicYear,
          executor: txn,
        );
        if (duplicate != null && duplicate.id != id) {
          throw const ConflictException(
            'هذه الشعبة موجودة مسبقاً للمادة والفصل الدراسي المحددين',
          );
        }
        await _sections.update(updated, executor: txn);
        return (await _sections.findById(id, executor: txn)) ?? updated;
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  Future<void> deleteSection(int sectionId) async {
    _session.require(Permission.manageSections);
    final current = await _sections.findById(sectionId);
    if (current == null) {
      throw const NotFoundException('الشعبة غير موجودة');
    }

    try {
      await _db.runInTransaction<void>((txn) async {
        final hasRows = await _sections.hasRelatedRows(
          sectionId,
          executor: txn,
        );
        if (hasRows) {
          throw const ValidationException(
            'لا يمكن حذف الشعبة لأنها مرتبطة بتسجيل طلاب أو بمحاضرات. '
            'احذف أو عالج السجلات المرتبطة أولاً.',
          );
        }
        await _sections.deleteById(sectionId, executor: txn);
      });
    } catch (e) {
      throw DbErrors.translate(e);
    }
  }

  void _validate({
    required int subjectId,
    required int instructorId,
    required String sectionNumber,
    required String semester,
    required String academicYear,
    String? currentSemester,
    String? currentAcademicYear,
  }) {
    // Values already stored (old data) stay editable when left unchanged.
    final semesterError = semester.trim() == currentSemester
        ? null
        : validators.semester(semester);
    final yearError = academicYear.trim() == currentAcademicYear
        ? null
        : validators.academicYear(academicYear);
    final error =
        validators.positiveInt(subjectId, 'المادة') ??
        validators.positiveInt(instructorId, 'المدرّس') ??
        validators.required(sectionNumber, 'رقم الشعبة مطلوب') ??
        validators.maxLength(sectionNumber, 30, 'رقم الشعبة') ??
        semesterError ??
        yearError;
    if (error != null) throw ValidationException(error);
  }

  Future<void> _ensureReferencesAreActive(
    int subjectId,
    int instructorId,
    DatabaseExecutor executor,
  ) async {
    final subject = await _subjects.findById(subjectId, executor: executor);
    if (subject == null) {
      throw const NotFoundException('المادة المحددة غير موجودة');
    }
    if (!subject.isActive) {
      throw const ValidationException('لا يمكن إنشاء شعبة لمادة معطّلة');
    }

    final instructor = await _instructors.findInfoById(
      instructorId,
      executor: executor,
    );
    if (instructor == null) {
      throw const NotFoundException('المدرّس المحدد غير موجود');
    }
    if (!instructor.isActive) {
      throw const ValidationException('لا يمكن إسناد الشعبة إلى مدرّس معطّل');
    }
  }
}
