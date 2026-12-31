import '../config/permissions.dart';
import '../database/dashboard_dao.dart';
import '../errors/app_exception.dart';
import '../models/attendance_report.dart';
import '../models/dashboard.dart';
import '../models/enums.dart';
import '../models/lecture.dart';
import 'report_service.dart';
import 'session_context.dart';

class DashboardService {
  DashboardService({
    required DashboardDao dashboardDao,
    required ReportService reportService,
    required this._session,
  }) : _dashboard = dashboardDao,
       _reports = reportService;

  final DashboardDao _dashboard;
  final ReportService _reports;
  final SessionContext _session;

  Future<DashboardSnapshot> loadDashboard() async {
    _session.require(Permission.viewDashboard);
    try {
      final instructorId = _session.role == UserRole.instructor
          ? _session.instructorId
          : null;
      final counts = await _dashboard.countEntities(instructorId: instructorId);

      final canViewAttendance = _session.can(Permission.viewAttendance);
      final attendance = canViewAttendance
          ? await _loadAttendanceSummary(instructorId)
          : null;
      final recentLectures = _session.can(Permission.viewLectures)
          ? await _dashboard.findRecentLectures(instructorId: instructorId)
          : const <Lecture>[];
      final recentAttendance = canViewAttendance
          ? await _dashboard.findRecentAttendance(instructorId: instructorId)
          : const <RecentAttendanceActivity>[];
      final trends = canViewAttendance
          ? await _dashboard.findAttendanceTrends(instructorId: instructorId)
          : const <AttendanceTrendPoint>[];

      // Institution-wide totals: everyone who follows statistics, not only
      // the roles that can edit them.
      final seesTotals = _session.role != UserRole.instructor;

      return DashboardSnapshot(
        totalStudents: _session.can(Permission.viewStudents)
            ? counts['students']
            : null,
        totalInstructors: _session.can(Permission.viewInstructors)
            ? counts['instructors']
            : null,
        totalSubjects: seesTotals ? counts['subjects'] : null,
        totalSections: seesTotals ? counts['sections'] : null,
        totalLectures: _session.can(Permission.viewLectures)
            ? counts['lectures']
            : null,
        totalEnrollments: _session.can(Permission.manageEnrollments)
            ? counts['enrollments']
            : null,
        attendance: attendance,
        recentLectures: recentLectures,
        recentAttendance: recentAttendance,
        trends: trends,
      );
    } catch (error) {
      throw DbErrors.translate(error);
    }
  }

  Future<AttendanceSummary> _loadAttendanceSummary(int? instructorId) async {
    final report = await _reports.getAttendanceReport(
      group: AttendanceReportGroup.overall,
    );
    final totalRecords = await _dashboard.countAttendanceRecords(
      instructorId: instructorId,
    );
    return AttendanceSummary.fromReport(report, totalRecords: totalRecords);
  }
}
