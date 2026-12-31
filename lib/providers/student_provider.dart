import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/student.dart';
import '../services/student_service.dart';

class StudentProvider extends ChangeNotifier {
  StudentProvider(this._service);
  final StudentService _service;

  List<Student> _students = const [];
  List<StudentEnrollment> _enrollments = const [];
  List<StudentAttendance> _attendance = const [];
  bool _loading = false;
  bool _detailsLoading = false;
  bool _busy = false;
  String? _error;
  String? _detailsError;
  Map<String, String> _fieldErrors = const {};
  bool _includeInactive = false;
  String _currentQuery = '';
  int _loadRequestId = 0;
  int _detailsRequestId = 0;
  int? _currentDetailsStudentId;
  bool _enrollmentsLoading = false;
  bool _attendanceLoading = false;
  String? _enrollmentsError;
  String? _attendanceError;
  String? _warning;
  DeleteResult? _lastDeleteResult;

  List<Student> get students => _students;
  List<StudentEnrollment> get enrollments => _enrollments;
  List<StudentAttendance> get attendance => _attendance;
  bool get loading => _loading;
  bool get detailsLoading => _detailsLoading;
  bool get busy => _busy;
  bool get isSaving => _busy;
  String? get error => _error;
  String? get errorMessage => _error;
  String? get detailsError => _detailsError;
  bool get enrollmentsLoading => _enrollmentsLoading;
  bool get attendanceLoading => _attendanceLoading;
  String? get enrollmentsError => _enrollmentsError;
  String? get attendanceError => _attendanceError;
  String? get warning => _warning;
  DeleteResult? get lastDeleteResult => _lastDeleteResult;
  Map<String, String> get fieldErrors => _fieldErrors;

  void clearError() {
    if (_error == null && _fieldErrors.isEmpty) return;
    _error = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  void clearFieldError(String field) {
    if (!_fieldErrors.containsKey(field)) return;
    final updated = Map<String, String>.from(_fieldErrors)..remove(field);
    _fieldErrors = updated;
    notifyListeners();
  }

  /// Forgets the previous user's data (called on logout). Silent on
  /// purpose: the next screen reloads and notifies.
  void reset() {
    _loadRequestId++; // drop late responses
    _detailsRequestId++;
    _students = const [];
    _enrollments = const [];
    _attendance = const [];
    _currentDetailsStudentId = null;
    _currentQuery = '';
    _loading = false;
    _detailsLoading = false;
    _enrollmentsLoading = false;
    _attendanceLoading = false;
    _error = null;
    _detailsError = null;
    _enrollmentsError = null;
    _attendanceError = null;
    _warning = null;
    _fieldErrors = const {};
  }

  Future<void> load({bool includeInactive = false, String? query}) async {
    _includeInactive = includeInactive;
    _currentQuery = query ?? '';
    final requestId = ++_loadRequestId;
    _loading = true;
    _error = null;
    _warning = null;
    notifyListeners();

    try {
      final students = await _service.listStudents(
        includeInactive: includeInactive,
        query: query,
      );
      if (requestId != _loadRequestId) return;
      _students = students;
    } catch (e) {
      if (requestId == _loadRequestId) _error = userMessage(e);
    } finally {
      if (requestId == _loadRequestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadDetails(int studentId) async {
    final requestId = ++_detailsRequestId;
    _currentDetailsStudentId = studentId;
    _detailsLoading = true;
    _detailsError = null;
    _enrollmentsLoading = true;
    _attendanceLoading = true;
    _enrollmentsError = null;
    _attendanceError = null;
    _enrollments = const [];
    _attendance = const [];
    notifyListeners();

    await Future.wait([
      () async {
        try {
          final rows = await _service.listStudentEnrollments(studentId);
          if (requestId != _detailsRequestId ||
              _currentDetailsStudentId != studentId) {
            return;
          }
          _enrollments = rows;
        } catch (e) {
          if (requestId == _detailsRequestId &&
              _currentDetailsStudentId == studentId) {
            _enrollmentsError = 'تعذر تحميل تسجيلات الطالب';
          }
        } finally {
          if (requestId == _detailsRequestId &&
              _currentDetailsStudentId == studentId) {
            _enrollmentsLoading = false;
            notifyListeners();
          }
        }
      }(),
      () async {
        try {
          final rows = await _service.listStudentAttendance(studentId);
          if (requestId != _detailsRequestId ||
              _currentDetailsStudentId != studentId) {
            return;
          }
          _attendance = rows;
        } catch (e) {
          if (requestId == _detailsRequestId &&
              _currentDetailsStudentId == studentId) {
            _attendanceError = 'تعذر تحميل سجل الحضور';
          }
        } finally {
          if (requestId == _detailsRequestId &&
              _currentDetailsStudentId == studentId) {
            _attendanceLoading = false;
            notifyListeners();
          }
        }
      }(),
    ]);

    if (requestId == _detailsRequestId &&
        _currentDetailsStudentId == studentId) {
      _detailsLoading = _enrollmentsLoading || _attendanceLoading;
      _detailsError = _enrollmentsError ?? _attendanceError;
      notifyListeners();
    }
  }

  Future<bool> create({
    required String studentNumber,
    required String fullName,
    String? email,
    String? phone,
    String? department,
    String? enrollmentYear,
    bool isActive = true,
  }) => _run(
    () => _service.createStudent(
      studentNumber: studentNumber,
      fullName: fullName,
      email: email,
      phone: phone,
      department: department,
      enrollmentYear: enrollmentYear,
      isActive: isActive,
    ),
  );

  Future<bool> update({
    required int id,
    required String studentNumber,
    required String fullName,
    String? email,
    String? phone,
    String? department,
    String? enrollmentYear,
    bool? isActive,
  }) => _run(
    () => _service.updateStudent(
      id: id,
      studentNumber: studentNumber,
      fullName: fullName,
      email: email,
      phone: phone,
      department: department,
      enrollmentYear: enrollmentYear,
      isActive: isActive,
    ),
  );

  Future<bool> setActive(int studentId, bool active) =>
      _run(() => _service.setActive(studentId, active));

  Future<bool> deleteStudent(int studentId) =>
      _run(() => _service.deleteStudent(studentId));

  Map<String, String> _mapFieldErrors(Object error) {
    if (error is ValidationException && error.field != null) {
      return {error.field!: error.message};
    }
    if (error is ConflictException && error.field != null) {
      return {error.field!: error.message};
    }
    return const {};
  }

  Future<bool> _run(Future<Object?> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    _warning = null;
    _fieldErrors = const {};
    _lastDeleteResult = null;
    notifyListeners();

    try {
      final result = await action();
      if (result is DeleteResult) _lastDeleteResult = result;
      try {
        final students = await _service.listStudents(
          includeInactive: _includeInactive,
          query: _currentQuery,
        );
        _students = students;
        _error = null;
      } catch (_) {
        _warning = 'تمت العملية بنجاح، ولكن تعذر تحديث القائمة.';
      }
      return true;
    } catch (e) {
      _fieldErrors = _mapFieldErrors(e);
      _error = _fieldErrors.isEmpty ? userMessage(e) : null;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
