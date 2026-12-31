import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/attendance_report.dart';
import '../services/report_service.dart';

class ReportProvider extends ChangeNotifier {
  ReportProvider(this._service);
  final ReportService _service;

  AttendanceReport? _report;
  AttendanceReportOptions? _options;
  bool _loading = false;
  String? _error;
  int _request = 0;

  AttendanceReport? get report => _report;
  AttendanceReportOptions? get options => _options;
  bool get loading => _loading;
  String? get error => _error;

  /// Forgets the previous user's data (called on logout). Silent on
  /// purpose: the next screen reloads and notifies.
  void reset() {
    _request++;
    _report = null;
    _options = null;
    _loading = false;
    _error = null;
  }

  Future<void> loadOptions() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _options = await _service.getFilterOptions();
    } catch (error) {
      _error = userMessage(error);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadReport({
    required AttendanceReportGroup group,
    AttendanceReportFilter filter = const AttendanceReportFilter(),
  }) async {
    final request = ++_request;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _service.getAttendanceReport(
        group: group,
        filter: filter,
      );
      if (request == _request) _report = result;
    } catch (error) {
      if (request == _request) _error = userMessage(error);
    } finally {
      if (request == _request) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }
}
