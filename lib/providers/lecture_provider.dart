import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/lecture.dart';
import '../services/lecture_service.dart';

/// Active filters of the lectures schedule (FR19).
class LectureFilter {
  const LectureFilter({
    this.dateFrom,
    this.dateTo,
    this.subjectId,
    this.instructorId,
  });

  final String? dateFrom;
  final String? dateTo;
  final int? subjectId;
  final int? instructorId;

  bool get isActive =>
      dateFrom != null ||
      dateTo != null ||
      subjectId != null ||
      instructorId != null;
}

/// State of the lectures list and forms. Business rules stay in the service.
class LectureProvider extends ChangeNotifier {
  LectureProvider(this._service);
  final LectureService _service;

  List<Lecture> _lectures = const [];
  LectureFilterOptions _options = const LectureFilterOptions();
  String _query = '';
  LectureFilter _filter = const LectureFilter();
  bool _loading = false;
  bool _busy = false;
  String? _error;
  int _loadGeneration = 0;

  List<Lecture> get lectures => _lectures;
  List<FilterOption> get subjectOptions => _options.subjects;
  List<FilterOption> get instructorOptions => _options.instructors;
  LectureFilter get filter => _filter;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  /// Loads the schedule. A passed [query] / [filter] replaces the stored one;
  /// the stored values are reused after create / update / cancel.
  /// Forgets the previous user's data (called on logout). Silent on
  /// purpose: the next screen reloads and notifies.
  void reset() {
    _loadGeneration++;
    _lectures = const [];
    _options = const LectureFilterOptions();
    _query = '';
    _filter = const LectureFilter();
    _loading = false;
    _error = null;
  }

  Future<void> load({String? query, LectureFilter? filter}) async {
    final generation = ++_loadGeneration;
    if (query != null) _query = query.trim();
    if (filter != null) _filter = filter;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _fetch();
      if (generation == _loadGeneration) _lectures = result;
    } catch (e) {
      if (generation == _loadGeneration) _error = userMessage(e);
    } finally {
      if (generation == _loadGeneration) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadFilterOptions() async {
    try {
      _options = await _service.filterOptions();
      notifyListeners();
    } catch (_) {
      // The filters are optional; the schedule still works without them.
    }
  }

  Future<bool> create({
    required int sectionId,
    required String lectureDate,
    required String startTime,
    required String endTime,
    String? topic,
  }) =>
      _run(
        () => _service.createLecture(
          sectionId: sectionId,
          lectureDate: lectureDate,
          startTime: startTime,
          endTime: endTime,
          topic: topic,
        ),
      );

  Future<bool> update({
    required int id,
    required int sectionId,
    required String lectureDate,
    required String startTime,
    required String endTime,
    String? topic,
  }) =>
      _run(
        () => _service.updateLecture(
          id: id,
          sectionId: sectionId,
          lectureDate: lectureDate,
          startTime: startTime,
          endTime: endTime,
          topic: topic,
        ),
      );

  Future<bool> cancel(int lectureId) =>
      _run(() => _service.cancelLecture(lectureId));

  Future<List<Lecture>> _fetch() => _service.listLectures(
        query: _query.isEmpty ? null : _query,
        dateFrom: _filter.dateFrom,
        dateTo: _filter.dateTo,
        subjectId: _filter.subjectId,
        instructorFilterId: _filter.instructorId,
      );

  Future<bool> _run(Future<Object?> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      _lectures = await _fetch();
      await loadFilterOptions();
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
