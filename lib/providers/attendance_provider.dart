import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/attendance.dart';
import '../services/attendance_service.dart';

enum _AttendanceQuery { lecture, student }

class AttendanceProvider extends ChangeNotifier {
  AttendanceProvider(this._service);
  final AttendanceService _service;

  List<Attendance> _attendance = const [];
  bool _loading = false;
  bool _busy = false;
  String? _error;
  _AttendanceQuery? _activeQuery;
  int? _activeQueryId;

  List<Attendance> get attendance => _attendance;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<void> loadByLecture(int lectureId) async {
    _activeQuery = _AttendanceQuery.lecture;
    _activeQueryId = lectureId;
    _attendance = const [];
    await _loadActiveQuery();
  }

  Future<void> loadByStudent(int studentId) async {
    _activeQuery = _AttendanceQuery.student;
    _activeQueryId = studentId;
    _attendance = const [];
    await _loadActiveQuery();
  }

  Future<bool> create(Attendance attendance) => _run(() async {
    await _service.createAttendance(attendance);
  });

  Future<bool> update(Attendance attendance) => _run(() async {
    await _service.updateAttendance(attendance);
  });

  Future<bool> deleteAttendance(int id) =>
      _run(() => _service.deleteAttendance(id));

  Future<void> _loadActiveQuery() async {
    final query = _activeQuery;
    final id = _activeQueryId;
    if (query == null || id == null) return;

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      if (query == _AttendanceQuery.lecture) {
        _attendance = await _service.getAttendanceByLecture(id);
      } else {
        _attendance = await _service.getAttendanceByStudent(id);
      }
    } catch (e) {
      _error = userMessage(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      try {
        await action();
      } catch (e) {
        _error = userMessage(e);
        return false;
      }

      try {
        await _loadActiveQuery();
      } catch (e) {
        _error = userMessage(e);
      }
      return true;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
