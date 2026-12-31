import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/enrollment.dart';
import '../services/enrollment_service.dart';

/// State for registrations in the currently selected section.
class EnrollmentProvider extends ChangeNotifier {
  EnrollmentProvider(this._service);
  final EnrollmentService _service;

  List<Enrollment> _items = const [];
  int? _sectionId;
  bool _loading = false;
  bool _busy = false;
  String? _error;

  List<Enrollment> get items => _items;
  int? get sectionId => _sectionId;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  /// Forgets the previous user's data (called on logout). Silent on
  /// purpose: the next screen reloads and notifies.
  void reset() {
    _items = const [];
    _sectionId = null;
    _error = null;
  }

  Future<void> loadForSection(int sectionId) async {
    _sectionId = sectionId;
    _items = const [];
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _service.listSectionEnrollments(sectionId);
    } catch (e) {
      _error = userMessage(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> enrollStudent(int studentId) {
    final sectionId = _sectionId;
    if (sectionId == null) return Future.value(false);
    return _run(
      () => _service.enrollStudent(
        studentId: studentId,
        sectionId: sectionId,
      ),
    );
  }

  Future<bool> withdrawEnrollment(int enrollmentId) =>
      _run(() => _service.withdrawEnrollment(enrollmentId));

  Future<bool> restoreEnrollment(int enrollmentId) =>
      _run(() => _service.restoreEnrollment(enrollmentId));

  Future<bool> _run(Future<Object?> Function() action) async {
    final sectionId = _sectionId;
    if (sectionId == null) {
      _error = 'يرجى اختيار شعبة أولاً';
      notifyListeners();
      return false;
    }

    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      _items = await _service.listSectionEnrollments(sectionId);
      return true;
    } catch (e) {
      _error = userMessage(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
