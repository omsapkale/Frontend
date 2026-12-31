import 'package:dio/dio.dart';

import '../../../core/network/app_failure.dart';
import '../../../core/utils/date_time_utils.dart';
import '../domain/mp_models.dart';
import 'mp_repository.dart';

class DioMorningProgramRepository implements MorningProgramRepository {
  DioMorningProgramRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<MpResult<MpAttendanceSheet>> fetchAttendanceSheet({
    required DateTime date,
    String? groupId,
    MpAttendanceFilter filter = MpAttendanceFilter.all,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/mp-incharge/attendance',
          queryParameters: {
            'date': AppDateTimeUtils.formatDateForApi(date),
            if (groupId != null) 'groupId': groupId,
            'status': filter.name.toUpperCase(),
          },
        );
        return MpAttendanceSheet.fromJson(
          res.data!['data'] as Map<String, dynamic>,
        );
      });

  @override
  Future<MpResult<MpAttendanceSheet>> saveAttendanceBulk({
    required DateTime date,
    required List<MpBulkEntryInput> entries,
    bool sendNotifications = true,
  }) =>
      _guard(() async {
        final res = await _dio.put<Map<String, dynamic>>(
          '/mp-incharge/attendance/bulk',
          data: {
            'date': AppDateTimeUtils.formatDateForApi(date),
            'entries': entries.map((e) => e.toJson()).toList(),
            'sendNotifications': sendNotifications,
          },
        );
        return MpAttendanceSheet.fromJson(
          res.data!['data'] as Map<String, dynamic>,
        );
      });

  @override
  Future<MpResult<List<MpActivity>>> fetchActivities({
    required String centreId,
    bool includeInactive = false,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/centres/$centreId/morning-program/activities',
          queryParameters: {'includeInactive': includeInactive},
        );
        final list = res.data!['data'] as List<dynamic>;
        return list
            .map((e) => MpActivity.fromJson(e as Map<String, dynamic>))
            .toList(growable: false);
      });

  @override
  Future<MpResult<MpActivity>> addActivity({
    required String centreId,
    required String code,
    required String name,
    String? sadhanaCrossCheckCode,
    int? displayOrder,
  }) =>
      _guard(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/centres/$centreId/morning-program/activities',
          data: {
            'code': code,
            'name': name,
            if (sadhanaCrossCheckCode != null)
              'sadhanaCrossCheckCode': sadhanaCrossCheckCode,
            if (displayOrder != null) 'displayOrder': displayOrder,
          },
        );
        return MpActivity.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  @override
  Future<MpResult<MpActivity>> updateActivity({
    required String centreId,
    required String activityId,
    String? name,
    int? displayOrder,
    bool? active,
  }) =>
      _guard(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/centres/$centreId/morning-program/activities/$activityId',
          data: {
            if (name != null) 'name': name,
            if (displayOrder != null) 'displayOrder': displayOrder,
            if (active != null) 'active': active,
          },
        );
        return MpActivity.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  @override
  Future<MpResult<MpCurrentAppointments>> fetchCurrentAppointments({
    String? centreId,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/mp-incharge/appointments/current',
          queryParameters: {
            if (centreId != null) 'centreId': centreId,
          },
        );
        return MpCurrentAppointments.fromJson(
          res.data!['data'] as Map<String, dynamic>,
        );
      });

  @override
  Future<MpResult<List<MpAppointment>>> fetchAppointmentHistory({
    String? centreId,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/mp-incharge/appointments/history',
          queryParameters: {
            if (centreId != null) 'centreId': centreId,
          },
        );
        final list = res.data!['data'] as List<dynamic>;
        return list
            .map((e) => MpAppointment.fromJson(e as Map<String, dynamic>))
            .toList(growable: false);
      });

  @override
  Future<MpResult<List<MpHandover>>> fetchHandovers() => _guard(() async {
        final res =
            await _dio.get<Map<String, dynamic>>('/mp-incharge/handovers');
        final list = res.data!['data'] as List<dynamic>;
        return list
            .map((e) => MpHandover.fromJson(e as Map<String, dynamic>))
            .toList(growable: false);
      });

  @override
  Future<MpResult<MpHandover>> createHandover({
    required String toDevoteeId,
    String? note,
  }) =>
      _guard(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/mp-incharge/handovers',
          data: {
            'toDevoteeId': toDevoteeId,
            if (note != null && note.isNotEmpty) 'note': note,
          },
        );
        return MpHandover.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  @override
  Future<MpResult<MpHandover>> decideHandover({
    required String handoverId,
    required bool approve,
    String? reason,
  }) =>
      _guard(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/mp-incharge/handovers/$handoverId/decision',
          data: {
            'decision': approve ? 'APPROVE' : 'REJECT',
            if (reason != null && reason.isNotEmpty) 'reason': reason,
          },
        );
        return MpHandover.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  @override
  Future<MpResult<MpHandover>> reclaimHandover(String handoverId) =>
      _guard(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/mp-incharge/handovers/$handoverId/reclaim',
        );
        return MpHandover.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  @override
  Future<MpResult<MpInsights>> fetchInsights({
    required DateTime startDate,
    required DateTime endDate,
    String? groupId,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/mp-incharge/insights',
          queryParameters: {
            'startDate': AppDateTimeUtils.formatDateForApi(startDate),
            'endDate': AppDateTimeUtils.formatDateForApi(endDate),
            if (groupId != null) 'groupId': groupId,
          },
        );
        return MpInsights.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  @override
  Future<MpResult<MpDevoteeHistory>> fetchMyMorningProgram({
    DateTime? startDate,
    DateTime? endDate,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/morning-program/me',
          queryParameters: {
            if (startDate != null)
              'startDate': AppDateTimeUtils.formatDateForApi(startDate),
            if (endDate != null)
              'endDate': AppDateTimeUtils.formatDateForApi(endDate),
          },
        );
        return MpDevoteeHistory.fromJson(
          res.data!['data'] as Map<String, dynamic>,
        );
      });

  @override
  Future<MpResult<MpPreacherDevoteeView>> fetchPreacherDevoteeView({
    required String devoteeId,
    DateTime? startDate,
    DateTime? endDate,
  }) =>
      _guard(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/preacher/devotees/$devoteeId/morning-program',
          queryParameters: {
            if (startDate != null)
              'startDate': AppDateTimeUtils.formatDateForApi(startDate),
            if (endDate != null)
              'endDate': AppDateTimeUtils.formatDateForApi(endDate),
          },
        );
        return MpPreacherDevoteeView.fromJson(
          res.data!['data'] as Map<String, dynamic>,
        );
      });

  Future<MpResult<T>> _guard<T>(Future<T> Function() fn) async {
    try {
      return MpSuccess(await fn());
    } on DioException catch (e) {
      return MpError(AppFailure.fromDioException(e));
    } catch (e, st) {
      return MpError(AppFailure.fromUnexpected(e, st));
    }
  }
}
