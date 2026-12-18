import 'package:flutter/foundation.dart';

import '../errors/app_exception.dart';
import '../models/lecture.dart';
import '../services/lecture_service.dart';

/// State of the lectures list and forms. Business rules stay in the service.
class LectureProvider extends ChangeNotifier {
  LectureProvider(this._service);
  final LectureService _service;

  List<Lecture> _lectures = const [];
  bool _loading = false;
  bool _busy = false;
  String? _error;

  List<Lecture> get lectures => _lectures;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<void> load({String? query}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _lectures = await _service.listLectures(query: query);
    } catch (e) {
      _error = userMessage(e);
    } finally {
      _loading = false;
      notifyListeners();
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

  Future<bool> _run(Future<Object?> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      _lectures = await _service.listLectures();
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
