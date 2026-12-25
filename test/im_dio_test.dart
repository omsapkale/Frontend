import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadhna_tracker/core/config/feature_flags.dart';
import 'package:sadhna_tracker/core/network/app_failure.dart';
import 'package:sadhna_tracker/features/im/data/dio_im_repository.dart';
import 'package:sadhna_tracker/features/im/data/im_dtos.dart';
import 'package:sadhna_tracker/features/im/domain/im_models.dart';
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
  group('DioImRepository v0.4.0', () {
    test('default FeatureFlags override is false', () {
      expect(FeatureFlags.proposedOverrideActive, isFalse);
      expect(FeatureFlags.imDayTable, isFalse);
      expect(FeatureFlags.imDevoteeLookup, isFalse);
      expect(FeatureFlags.imCustomSeva, isFalse);
      expect(FeatureFlags.imAppointments, isFalse);
    });

    test('calls all non-proposed /im/* endpoints and gates x-proposed calls',
        () async {
      final capturedPaths = <String>[];
      Map<String, dynamic>? lastAssignmentBody;
      final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:8080/api/v1'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        capturedPaths.add(options.path);
        if (options.path == '/im/dashboard') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"centreId":"c-ggd","totalBookingsCount":24,"pendingReplacementsCount":2,"pendingCompletionsCount":5,"activeShortagesCount":3},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/im/seva/catalogue/s1') {
          return ResponseBody.fromString(
            '{"type":"about:blank","title":"Conflict","status":409,"detail":"Capacity below assigned.","code":"CAPACITY_BELOW_ASSIGNED"}',
            409,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/problem+json'],
            },
          );
        }
        if (options.path == '/im/seva/assignments') {
          lastAssignmentBody = options.data as Map<String, dynamic>;
          return ResponseBody.fromString(
            '{"success":true,"message":"Created","data":{"id":"a1","devoteeId":"u1","devoteeName":"Dhruv","sevaId":"s1","sevaName":"Corridor Area","assignmentDate":"2026-12-26","status":"ASSIGNED"},"meta":null}',
            201,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/im/seva/assignments/a1') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"id":"a1","devoteeId":"u1","devoteeName":"Dhruv","sevaId":"s1","sevaName":"Corridor Area","assignmentDate":"2026-12-26","status":"RELEASED"},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/im/seva/completions/c1/decision') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"id":"c1","assignmentId":"a1","completed":true,"reportedAt":"2026-12-25T10:00:00Z","verificationStatus":"REJECTED","rejectionReason":"Incomplete"},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/im/seva/shortages') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":[{"sevaId":"s1","sevaName":"Corridor Area","date":"2026-12-26","requiredCount":2,"assignedCount":1,"shortageCount":1}],"meta":{"page":0,"size":50,"totalElements":1,"totalPages":1}}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/im/appointments/resign') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"id":"ap1","centreId":"c-ggd","devoteeId":"u-im","devoteeName":"Mock IM","status":"ENDED","startedAt":"2026-10-01T06:00:00Z","endedAt":"2026-12-25T11:00:00Z"},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        return ResponseBody.fromString('{}', 404);
      });

      final repo = DioImRepository(dio);

      final dash =
          (await repo.fetchDashboard() as ImSuccess<ImDashboardData>).value;
      expect(dash.totalBookingsCount, 24);
      expect(dash.pendingReplacementsCount, 2);

      final capErr = await repo.updateSevaCapacity(
        's1',
        const ImSevaCapacityUpdateRequestDto(capacityPerDay: 1),
      );
      expect((capErr as ImError<SevaCatalogueItem>).failure, isA<ConflictFailure>());

      final created = (await repo.createAssignment(
        SevaAssignmentCreateRequestDto(
          devoteeId: 'u1',
          sevaId: 's1',
          assignmentDate: DateTime(2026, 12, 26),
          overrideFrequencyLimit: true,
          overrideReason: 'Festival day coverage',
        ),
      ) as ImSuccess<SevaAssignmentData>)
          .value;
      expect(created.status, SevaAssignmentDataStatus.assigned);
      expect(lastAssignmentBody?['overrideFrequencyLimit'], isTrue);
      expect(lastAssignmentBody?['overrideReason'], 'Festival day coverage');

      final released = (await repo.updateAssignment(
        'a1',
        const SevaAssignmentUpdateRequestDto(status: 'RELEASED'),
      ) as ImSuccess<SevaAssignmentData>)
          .value;
      expect(released.status, SevaAssignmentDataStatus.released);

      final decided = (await repo.decideCompletion(
        'c1',
        const DecisionRequestDto(
          decision: DecisionAction.reject,
          reason: 'Incomplete',
        ),
      ) as ImSuccess<SevaCompletion>)
          .value;
      expect(decided.verificationStatus, SevaVerificationStatus.rejected);

      final shortages =
          (await repo.fetchShortages() as ImSuccess<List<SevaShortageItem>>)
              .value;
      expect(shortages.single.shortageCount, 1);

      final resigned =
          (await repo.resignAppointment() as ImSuccess<ImAppointmentData>).value;
      expect(resigned.status, ImAppointmentStatus.ended);

      // Verify x-proposed endpoints make ZERO HTTP calls when flags are off.
      final beforeProposed = capturedPaths.length;
      expect(
        (await repo.fetchDayTable(DateTime(2026, 12, 26))
                as ImSuccess<List<SevaAvailabilityItem>>)
            .value,
        isEmpty,
      );
      expect(
        (await repo.fetchDevotees() as ImSuccess<List<ImDevoteeLookupItem>>)
            .value,
        isEmpty,
      );
      expect(
        (await repo.endDevoteeBreak('u1') as ImError<void>).failure.code,
        'FEATURE_DISABLED',
      );
      expect(
        (await repo.createCustomSeva(
          CustomSevaCreateRequestDto(
            name: 'Special Seva',
            dates: <DateTime>[DateTime(2026, 12, 26)],
            capacity: 2,
          ),
        ) as ImError<SevaCatalogueItem>)
            .failure
            .code,
        'FEATURE_DISABLED',
      );
      expect(
        (await repo.fetchCurrentAppointment()
                as ImSuccess<ImAppointmentData?>)
            .value,
        isNull,
      );
      expect(
        (await repo.fetchAppointmentHistory()
                as ImSuccess<List<ImAppointmentData>>)
            .value,
        isEmpty,
      );
      expect(capturedPaths.length, beforeProposed);
    });
  });
}
