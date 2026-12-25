import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadhna_tracker/features/seva/data/dio_seva_repository.dart';
import 'package:sadhna_tracker/features/seva/data/seva_dtos.dart';
import 'package:sadhna_tracker/features/seva/domain/seva_models.dart';
import 'package:sadhna_tracker/shared/models/decision_request.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}

void main() {
  group('DioSevaRepository v0.4.0', () {
    test('parses catalogue, roster cells, 9-value assignment status & completions',
        () async {
      final capturedPaths = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:8080/api/v1'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        capturedPaths.add(options.path);
        if (options.path == '/seva/catalogue') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":[{"id":"s1","name":"Morning Offering","capacityPerDay":1,"frequencyLimit":{"scope":"CENTRE","maxDaysPerWeek":2},"offeringWindow":{"type":"MORNING_OFFERING","startTimeIst":"05:00","endTimeIst":"10:00"},"groupEligibility":["ARJUNA"],"isCustom":false,"active":true}],"meta":{"page":0,"size":50,"totalElements":1,"totalPages":1}}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/seva/roster/weekly') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"weekStartDate":"2026-12-21","weekEndDate":"2026-12-27","cells":[{"sevaId":"s1","sevaName":"Morning Offering","date":"2026-12-21","capacity":2,"vacantCount":1,"assignments":[{"id":"a1","devoteeId":"u1","devoteeName":"Ravi Pr","sevaId":"s1","sevaName":"Morning Offering","assignmentDate":"2026-12-21","status":"RELEASED"}]}]},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/seva/assignments/me') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":[{"id":"a1","devoteeId":"u1","devoteeName":"Ravi Pr","sevaId":"s1","sevaName":"Morning Offering","assignmentDate":"2026-12-21","status":"LATE_VERIFIED"}],"meta":{"page":0,"size":50,"totalElements":1,"totalPages":1}}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/seva/assignments/a1/completion') {
          return ResponseBody.fromString(
            '{"success":true,"message":"Created","data":{"id":"c1","assignmentId":"a1","completed":true,"reportedAt":"2026-12-21T03:00:00Z","verificationStatus":"AWAITING_VERIFICATION","remarks":"Done"},"meta":null}',
            201,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        return ResponseBody.fromString('{}', 404);
      });

      final repo = DioSevaRepository(dio);

      final cat =
          (await repo.fetchCatalogue() as SevaSuccess<List<SevaCatalogueItem>>)
              .value;
      expect(cat.single.capacityPerDay, 1);
      expect(cat.single.frequencyLimit?.maxDaysPerWeek, 2);
      expect(cat.single.offeringWindow?.startTimeIst, '05:00');
      expect(cat.single.offeringWindow?.endTimeIst, '10:00');

      final roster = (await repo.fetchWeeklyRoster(DateTime(2026, 12, 23))
              as SevaSuccess<WeeklySevaRosterData>)
          .value;
      expect(roster.cells.single.vacantCount, 1);
      expect(
        roster.cells.single.assignments.single.status,
        SevaAssignmentDataStatus.released,
      );

      final mine = (await repo.fetchMyAssignments()
              as SevaSuccess<List<SevaAssignmentData>>)
          .value;
      expect(mine.single.status, SevaAssignmentDataStatus.lateVerified);

      final cmp = (await repo.reportCompletion(
        'a1',
        const SevaCompletionReportRequestDto(completed: true, remarks: 'Done'),
      ) as SevaSuccess<SevaCompletion>)
          .value;
      expect(
        cmp.verificationStatus,
        SevaVerificationStatus.awaitingVerification,
      );

      // All x-proposed endpoints return empty/null/disabled with ZERO HTTP calls.
      final callsBeforeProposed = capturedPaths.length;
      expect(
        (await repo.fetchWeekStatus(DateTime(2026, 12, 21))
                as SevaSuccess<SevaWeekStatusData?>)
            .value,
        isNull,
      );
      expect(
        (await repo.fetchAvailability(DateTime(2026, 12, 21))
                as SevaSuccess<List<SevaAvailabilityItem>>)
            .value,
        isEmpty,
      );
      expect(
        (await repo.fetchWeeklyProgress(DateTime(2026, 12, 21))
                as SevaSuccess<SevaWeeklyProgressData?>)
            .value,
        isNull,
      );
      expect(
        (await repo.bookSeva(
          SevaBookingCreateRequestDto(
            sevaId: 's1',
            date: DateTime(2026, 12, 21),
          ),
        ) as SevaError<SevaAssignmentData>)
            .failure
            .code,
        'FEATURE_DISABLED',
      );
      expect(
        (await repo.decideReplacement(
          'r1',
          const DecisionRequestDto(decision: DecisionAction.approve),
        ) as SevaError<SevaReplacementRequestData>)
            .failure
            .code,
        'FEATURE_DISABLED',
      );
      expect(capturedPaths.length, callsBeforeProposed);
    });
  });
}
