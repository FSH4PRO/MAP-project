import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/section.dart';
import '../services/section_service.dart';

/// State for the sections screens. No SQL or business rules here.
class SectionProvider extends ChangeNotifier {
  SectionProvider(this._service);
  final SectionService _service;

  List<Section> _sections = const [];
  bool _loading = false;
  bool _busy = false;
  String? _error;

  List<Section> get sections => _sections;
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
    _sections = const [];
    _error = null;
  }

  Future<void> load({String? query}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _sections = await _service.listSections(query: query);
    } catch (e) {
      _error = userMessage(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadForLectureForm() async {
    _sections = const [];
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _sections = await _service.listForLectureForm();
    } catch (e) {
      _error = userMessage(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> create({
    required int subjectId,
    required int instructorId,
    required String sectionNumber,
    required String semester,
    required String academicYear,
  }) =>
      _run(
        () => _service.createSection(
          subjectId: subjectId,
          instructorId: instructorId,
          sectionNumber: sectionNumber,
          semester: semester,
          academicYear: academicYear,
        ),
      );

  Future<bool> update({
    required int id,
    required int subjectId,
    required int instructorId,
    required String sectionNumber,
    required String semester,
    required String academicYear,
  }) =>
      _run(
        () => _service.updateSection(
          id: id,
          subjectId: subjectId,
          instructorId: instructorId,
          sectionNumber: sectionNumber,
          semester: semester,
          academicYear: academicYear,
        ),
      );

  Future<bool> delete(int sectionId) =>
      _run(() => _service.deleteSection(sectionId));

  Future<bool> _run(Future<Object?> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      _sections = await _service.listSections();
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
