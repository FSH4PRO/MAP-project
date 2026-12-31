import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/subject.dart';
import '../services/subject_service.dart';

class SubjectProvider extends ChangeNotifier {
  SubjectProvider(this._service);
  final SubjectService _service;

  List<Subject> _subjects = const [];
  bool _loading = false;
  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};
  bool _includeInactive = false;
  String _currentQuery = '';
  int _loadRequestId = 0;
  String? _warning;
  DeleteResult? _lastDeleteResult;

  List<Subject> get subjects => _subjects;
  bool get loading => _loading;
  bool get busy => _busy;
  bool get isSaving => _busy;
  String? get error => _error;
  String? get errorMessage => _error;
  Map<String, String> get fieldErrors => _fieldErrors;
  String? get warning => _warning;
  DeleteResult? get lastDeleteResult => _lastDeleteResult;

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
    _loadRequestId++;
    _subjects = const [];
    _currentQuery = '';
    _loading = false;
    _error = null;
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
      final subjects = await _service.listSubjects(
        includeInactive: includeInactive,
        query: query,
      );
      if (requestId != _loadRequestId) return;
      _subjects = subjects;
    } catch (e) {
      if (requestId == _loadRequestId) _error = userMessage(e);
    } finally {
      if (requestId == _loadRequestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> create({
    required String subjectCode,
    required String subjectName,
    required int creditHours,
    String? department,
    bool isActive = true,
  }) => _run(
    () => _service.createSubject(
      subjectCode: subjectCode,
      subjectName: subjectName,
      creditHours: creditHours,
      department: department,
      isActive: isActive,
    ),
  );

  Future<bool> update({
    required int id,
    required String subjectCode,
    required String subjectName,
    required int creditHours,
    String? department,
    bool? isActive,
  }) => _run(
    () => _service.updateSubject(
      id: id,
      subjectCode: subjectCode,
      subjectName: subjectName,
      creditHours: creditHours,
      department: department,
      isActive: isActive,
    ),
  );

  Future<bool> setActive(int subjectId, bool active) =>
      _run(() => _service.setActive(subjectId, active));

  Future<bool> deleteSubject(int subjectId) =>
      _run(() => _service.deleteSubject(subjectId));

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
        final subjects = await _service.listSubjects(
          includeInactive: _includeInactive,
          query: _currentQuery,
        );
        _subjects = subjects;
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
