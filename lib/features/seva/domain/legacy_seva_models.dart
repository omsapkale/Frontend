// Temporary v0.2.0 compatibility types kept SOLELY so the unmigrated IM module
// (`lib/features/im/`) and `test/im_test.dart` keep compiling untouched.
// Module 7 (Seva v2) does NOT import or use these legacy types.
// Remove this file once IM is migrated to v0.4.0 in a subsequent batch.

@Deprecated('Legacy v0.2.0 type — kept only for unmigrated IM module.')
enum SevaRequestStatus {
  pending('PENDING', 'Pending'),
  assigned('ASSIGNED', 'Assigned'),
  alternativeSevaAssigned('ALTERNATIVE_SEVA_ASSIGNED', 'Alternative Assigned'),
  rejected('REJECTED', 'Rejected'),
  withdrawn('WITHDRAWN', 'Withdrawn');

  const SevaRequestStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

@Deprecated('Legacy v0.2.0 type — kept only for unmigrated IM module.')
enum SevaAssignmentStatus {
  assigned('ASSIGNED', 'Assigned'),
  completedReported('COMPLETED_REPORTED', 'Completion Reported'),
  verified('VERIFIED', 'Verified'),
  rejected('REJECTED', 'Rejected'),
  cancelled('CANCELLED', 'Cancelled');

  const SevaAssignmentStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

@Deprecated('Legacy v0.2.0 type — kept only for unmigrated IM module.')
class SevaSlot {
  const SevaSlot({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    this.capacity,
    this.assignedCount,
    required this.active,
  });

  final String id;
  final String name;
  final String startTime;
  final String endTime;
  final int? capacity;
  final int? assignedCount;
  final bool active;
}

@Deprecated('Legacy v0.2.0 type — kept only for unmigrated IM module.')
class SevaRequest {
  const SevaRequest({
    required this.id,
    required this.devoteeId,
    required this.devoteeName,
    required this.sevaId,
    required this.sevaName,
    required this.slotId,
    required this.slotName,
    required this.requestedDate,
    required this.status,
    this.remarks,
    required this.createdAt,
  });

  final String id;
  final String devoteeId;
  final String devoteeName;
  final String sevaId;
  final String sevaName;
  final String slotId;
  final String slotName;
  final DateTime requestedDate;
  final SevaRequestStatus status;
  final String? remarks;
  final DateTime createdAt;
}

@Deprecated('Legacy v0.2.0 type — kept only for unmigrated IM module.')
class SevaAssignment {
  const SevaAssignment({
    required this.id,
    required this.devoteeId,
    required this.devoteeName,
    required this.sevaId,
    required this.sevaName,
    required this.assignmentDate,
    required this.slot,
    required this.status,
  });

  final String id;
  final String devoteeId;
  final String devoteeName;
  final String sevaId;
  final String sevaName;
  final DateTime assignmentDate;
  final SevaSlot slot;
  final SevaAssignmentStatus status;
}

@Deprecated('Legacy v0.2.0 type — kept only for unmigrated IM module.')
class SevaChangeRequest {
  const SevaChangeRequest({
    required this.id,
    required this.assignmentId,
    required this.devoteeId,
    this.requestedSlotId,
    this.requestedDate,
    required this.status,
    required this.reason,
    this.decisionReason,
    required this.createdAt,
  });

  final String id;
  final String assignmentId;
  final String devoteeId;
  final String? requestedSlotId;
  final DateTime? requestedDate;
  final String status;
  final String reason;
  final String? decisionReason;
  final DateTime createdAt;
}
