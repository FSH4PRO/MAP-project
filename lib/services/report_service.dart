import '../config/permissions.dart';
import '../database/report_dao.dart';
import '../errors/app_exception.dart';
import '../models/attendance_report.dart';
import '../models/dashboard.dart';
import '../models/enums.dart';
import 'session_context.dart';

class ReportService {
  ReportService({required ReportDao reportDao, required this._session})
    : _reports = reportDao;

  final ReportDao _reports;
  final SessionContext _session;

  /// Student 2 contract: summary for one student, optionally scoped to a
  /// subject.
  Future<AttendanceSummary> studentSummary(
    int studentId, {
    int? subjectId,
  }) async {
    _session.require(Permission.viewReports);
    if (studentId <= 0) {
      throw const ValidationException('معرّف الطالب غير صالح');
    }
    final report = await getAttendanceReport(
      group: AttendanceReportGroup.student,
      filter: AttendanceReportFilter(
        studentId: studentId,
        subjectId: subjectId,
      ),
    );
    return AttendanceSummary.fromReport(report);
  }

  Future<AttendanceReport> getAttendanceReport({
    required AttendanceReportGroup group,
    AttendanceReportFilter filter = const AttendanceReportFilter(),
  }) async {
    _session.require(Permission.viewReports);
    _validate(filter);
    try {
      final instructorId = _session.role == UserRole.instructor
          ? _requireInstructorId()
          : null;
      final rows = await _reports.findRows(
        filter,
        group,
        scopedInstructorId: instructorId,
      );
      return AttendanceReport(group: group, rows: rows);
    } catch (error) {
      throw DbErrors.translate(error);
    }
  }

  Future<AttendanceReportOptions> getFilterOptions() async {
    _session.require(Permission.viewReports);
    try {
      return await _reports.findOptions(
        instructorId: _session.role == UserRole.instructor
            ? _requireInstructorId()
            : null,
      );
    } catch (error) {
      throw DbErrors.translate(error);
    }
  }

  int _requireInstructorId() {
    final id = _session.instructorId;
    if (id == null) {
      throw const PermissionException(
        'Instructor account is not linked to an instructor record.',
      );
    }
    return id;
  }

  void _validate(AttendanceReportFilter filter) {
    for (final id in [
      filter.studentId,
      filter.instructorId,
      filter.subjectId,
      filter.sectionId,
      filter.lectureId,
    ]) {
      if (id != null && id <= 0) {
        throw const ValidationException('Report filter IDs must be positive.');
      }
    }
    if (filter.status != null &&
        !const {
          'present',
          'absent',
          'late',
          'excused',
        }.contains(filter.status)) {
      throw const ValidationException('Unsupported attendance status.');
    }
    for (final date in [filter.fromDate, filter.toDate]) {
      if (date != null && !_validDate(date)) {
        throw const ValidationException('Report dates must use yyyy-MM-dd.');
      }
    }
    if (filter.fromDate != null &&
        filter.toDate != null &&
        filter.fromDate!.compareTo(filter.toDate!) > 0) {
      throw const ValidationException('Start date must not be after end date.');
    }
  }

  bool _validDate(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final date = DateTime.tryParse(value);
    return date != null && date.toIso8601String().substring(0, 10) == value;
  }
}
