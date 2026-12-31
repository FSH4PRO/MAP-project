import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/attendance.dart';
import '../models/student.dart';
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
  AttendanceFilter? _activeFilter;
  AttendanceStatistics? _statistics;
  List<Student> _roster = const [];
  int? _rosterLectureId;
  bool _rosterLoaded = false;
  int _rosterLoadGeneration = 0;
  int _loadGeneration = 0;
  int _statisticsGeneration = 0;

  List<Attendance> get attendance => _attendance;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;
  AttendanceStatistics? get statistics => _statistics;
  List<Student> get roster => _roster;
  int? get rosterLectureId => _rosterLectureId;
  bool get rosterLoaded => _rosterLoaded;

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  /// Forgets the previous user's data (called on logout). Silent on
  /// purpose: the next screen reloads and notifies.
  void reset() {
    _rosterLoadGeneration++;
    _loadGeneration++;
    _statisticsGeneration++;
    _attendance = const [];
    _roster = const [];
    _rosterLectureId = null;
    _rosterLoaded = false;
    _statistics = null;
    _activeQuery = null;
    _activeQueryId = null;
    _activeFilter = null;
    _loading = false;
    _error = null;
  }

  Future<void> loadByLecture(int lectureId) async {
    _activeFilter = null;
    _activeQuery = _AttendanceQuery.lecture;
    _activeQueryId = lectureId;
    _attendance = const [];
    await _loadActiveQuery();
  }

  Future<void> loadByStudent(int studentId) async {
    _activeFilter = null;
    _activeQuery = _AttendanceQuery.student;
    _activeQueryId = studentId;
    _attendance = const [];
    await _loadActiveQuery();
  }

  Future<void> loadHistory({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async {
    ++_statisticsGeneration;
    _activeQuery = null;
    _activeQueryId = null;
    _activeFilter = filter;
    _attendance = const [];
    await _loadActiveQuery();
  }

  Future<void> refresh() => _loadActiveQuery();

  Future<void> loadRoster(int lectureId) async {
    final generation = ++_rosterLoadGeneration;

    // Invalidate any previous attendance query as well as its roster. A late
    // result for the previous lecture must not become visible or saveable.
    ++_loadGeneration;
    _rosterLectureId = lectureId;
    _rosterLoaded = false;
    _roster = const [];
    _attendance = const [];
    _activeFilter = null;
    _activeQuery = _AttendanceQuery.lecture;
    _activeQueryId = lectureId;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final roster = await _service.getEnrolledStudentsForLecture(lectureId);
      if (generation != _rosterLoadGeneration) return;

      _roster = roster;
      await loadByLecture(lectureId);

      if (generation != _rosterLoadGeneration) return;
      if (_error == null) {
        _rosterLoaded = true;
      } else {
        _roster = const [];
        _attendance = const [];
      }
    } catch (e) {
      if (generation == _rosterLoadGeneration) {
        _roster = const [];
        _rosterLoaded = false;
        _attendance = const [];
        _error = userMessage(e);
      }
    } finally {
      if (generation == _rosterLoadGeneration) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> saveLectureAttendance(List<Attendance> records) =>
      _run(() async {
        await _service.saveLectureAttendance(records);
      });

  Future<void> loadStatistics({
    AttendanceFilter filter = const AttendanceFilter(),
  }) async {
    final generation = ++_statisticsGeneration;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _service.getAttendanceStatistics(filter: filter);
      if (generation == _statisticsGeneration) _statistics = result;
    } catch (e) {
      if (generation == _statisticsGeneration) _error = userMessage(e);
    } finally {
      if (generation == _statisticsGeneration) {
        _loading = false;
        notifyListeners();
      }
    }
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
    final filter = _activeFilter;
    if ((query == null || id == null) && filter == null) return;
    final generation = ++_loadGeneration;

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      if (filter != null) {
        final result = await _service.getAttendanceHistory(filter: filter);
        if (generation == _loadGeneration) _attendance = result;
      } else if (query == _AttendanceQuery.lecture) {
        final result = await _service.getAttendanceByLecture(id!);
        if (generation == _loadGeneration) _attendance = result;
      } else {
        final result = await _service.getAttendanceByStudent(id!);
        if (generation == _loadGeneration) _attendance = result;
      }
    } catch (e) {
      if (generation == _loadGeneration) _error = userMessage(e);
    } finally {
      if (generation == _loadGeneration) {
        _loading = false;
        notifyListeners();
      }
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
