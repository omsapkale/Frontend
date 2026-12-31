import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/app_failure.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/server_clock.dart';
import '../domain/mp_models.dart';
import '../domain/mp_notification_engine.dart';
import 'dio_mp_repository.dart';
import 'mock_mp_repository.dart';

sealed class MpResult<T> {
  const MpResult();
}

final class MpSuccess<T> extends MpResult<T> {
  const MpSuccess(this.data, {this.notifications = const []});

  final T data;
  final List<MpNotificationMessage> notifications;
}

final class MpError<T> extends MpResult<T> {
  const MpError(this.failure);

  final AppFailure failure;
}

abstract interface class MorningProgramRepository {
  Future<MpResult<MpAttendanceSheet>> fetchAttendanceSheet({
    required DateTime date,
    String? groupId,
    MpAttendanceFilter filter = MpAttendanceFilter.all,
  });

  Future<MpResult<MpAttendanceSheet>> saveAttendanceBulk({
    required DateTime date,
    required List<MpBulkEntryInput> entries,
    bool sendNotifications = true,
  });

  Future<MpResult<List<MpActivity>>> fetchActivities({
    required String centreId,
    bool includeInactive = false,
  });

  Future<MpResult<MpActivity>> addActivity({
    required String centreId,
    required String code,
    required String name,
    String? sadhanaCrossCheckCode,
    int? displayOrder,
  });

  Future<MpResult<MpActivity>> updateActivity({
    required String centreId,
    required String activityId,
    String? name,
    int? displayOrder,
    bool? active,
  });

  Future<MpResult<MpCurrentAppointments>> fetchCurrentAppointments({
    String? centreId,
  });

  Future<MpResult<List<MpAppointment>>> fetchAppointmentHistory({
    String? centreId,
  });

  Future<MpResult<List<MpHandover>>> fetchHandovers();

  Future<MpResult<MpHandover>> createHandover({
    required String toDevoteeId,
    String? note,
  });

  Future<MpResult<MpHandover>> decideHandover({
    required String handoverId,
    required bool approve,
    String? reason,
  });

  Future<MpResult<MpHandover>> reclaimHandover(String handoverId);

  Future<MpResult<MpInsights>> fetchInsights({
    required DateTime startDate,
    required DateTime endDate,
    String? groupId,
  });

  Future<MpResult<MpDevoteeHistory>> fetchMyMorningProgram({
    DateTime? startDate,
    DateTime? endDate,
  });

  Future<MpResult<MpPreacherDevoteeView>> fetchPreacherDevoteeView({
    required String devoteeId,
    DateTime? startDate,
    DateTime? endDate,
  });
}

final mpNotificationEngineProvider = Provider<MpNotificationEngine>((ref) {
  return MpNotificationEngine();
});

final morningProgramRepositoryProvider =
    Provider<MorningProgramRepository>((ref) {
  if (AppEnv.useMock) {
    return MockMorningProgramRepository(
      serverClock: ref.watch(serverClockProvider),
      notificationEngine: ref.watch(mpNotificationEngineProvider),
    );
  }
  return DioMorningProgramRepository(dio: ref.watch(dioProvider));
});
