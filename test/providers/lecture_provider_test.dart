import 'dart:async';

import 'package:final_project/database/lecture_dao.dart';
import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/section_dao.dart';
import 'package:final_project/models/lecture.dart';
import 'package:final_project/providers/lecture_provider.dart';
import 'package:final_project/services/lecture_service.dart';
import 'package:final_project/services/session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the newest overlapping lecture load publishes state', () async {
    final service = _ControlledLectureService();
    final provider = LectureProvider(service);

    final olderLoad = provider.load(
      query: '',
      filter: const LectureFilter(subjectId: 11),
    );
    expect(service.requests[11], isNotNull);
    expect(provider.loading, isTrue);

    final latestLoad = provider.load(
      query: '',
      filter: const LectureFilter(subjectId: 22),
    );
    expect(service.requests[22], isNotNull);

    service.requests[22]!.complete([_lecture(220, 22)]);
    await latestLoad;

    expect(provider.lectures.map((lecture) => lecture.id), [220]);
    expect(provider.loading, isFalse);
    expect(provider.error, isNull);

    service.requests[11]!.complete([_lecture(110, 11)]);
    await olderLoad;

    expect(provider.lectures.map((lecture) => lecture.id), [220]);
    expect(provider.loading, isFalse);
    expect(provider.error, isNull);
    expect(provider.filter.subjectId, 22);
  });

  test('an older success cannot replace the latest request error', () async {
    final service = _ControlledLectureService();
    final provider = LectureProvider(service);

    final olderLoad = provider.load(
      query: '',
      filter: const LectureFilter(subjectId: 11),
    );
    final latestLoad = provider.load(
      query: '',
      filter: const LectureFilter(subjectId: 22),
    );

    service.requests[22]!.completeError(StateError('latest request failed'));
    await latestLoad;
    final latestError = provider.error;

    service.requests[11]!.complete([_lecture(110, 11)]);
    await olderLoad;

    expect(provider.lectures, isEmpty);
    expect(provider.error, latestError);
    expect(provider.error, isNotNull);
    expect(provider.loading, isFalse);
  });
}

class _ControlledLectureService extends LectureService {
  _ControlledLectureService()
    : this._(DatabaseHelper.forTesting());

  _ControlledLectureService._(DatabaseHelper database)
    : super(
        lectureDao: LectureDao(database),
        sectionDao: SectionDao(database),
        db: database,
        session: SessionContext(),
      );

  final Map<int, Completer<List<Lecture>>> requests = {};

  @override
  Future<List<Lecture>> listLectures({
    String? query,
    String? dateFrom,
    String? dateTo,
    int? subjectId,
    int? instructorFilterId,
  }) => requests.putIfAbsent(subjectId!, Completer<List<Lecture>>.new).future;
}

Lecture _lecture(int id, int subjectId) => Lecture(
  id: id,
  sectionId: id,
  lectureDate: '2026-10-10',
  startTime: '09:00',
  endTime: '10:00',
  subjectId: subjectId,
);
