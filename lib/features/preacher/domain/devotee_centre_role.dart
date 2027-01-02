import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Centre appointment roles a Preacher can assign to a devotee.
///
/// Business rule:
/// - A devotee may hold **at most one** active centre designation at a time.
/// - `Profile → Account → Role` for EVERY designation (IM, MP Incharge, and any
///   future designation such as OC / Kitchen Incharge) must open a lightweight
///   **Role & Appointment** page (appointed date, appointed by, handover,
///   resign, history) — never the full operational workspace.
/// - [im] and [morningProgramIncharge] have dedicated live workflows.
/// [oc] and [kitchenIncharge] are wired for appointment & Profile → Role
/// display ahead of future role dashboards.
enum DevoteeCentreRole {
  im(
    code: 'IM',
    shortLabel: 'IM',
    label: 'IM (In-charge Manager)',
    description: 'Manages Seva roster, shortages, and completion verification.',
    isLive: true,
  ),
  oc(
    code: 'OC',
    shortLabel: 'OC',
    label: 'OC (Overall Coordinator)',
    description: 'Coordinates overall centre operations and teams.',
    isLive: false,
  ),
  morningProgramIncharge(
    code: 'MORNING_PROGRAM_INCHARGE',
    shortLabel: 'MP Incharge',
    label: 'Morning Program Incharge',
    description:
        'Records daily morning program attendance for active residents.',
    isLive: true,
  ),
  kitchenIncharge(
    code: 'KITCHEN_INCHARGE',
    shortLabel: 'Kitchen Incharge',
    label: 'Kitchen Incharge',
    description: 'Oversees kitchen prasādam planning and kitchen Seva team.',
    isLive: false,
  );

  const DevoteeCentreRole({
    required this.code,
    required this.shortLabel,
    required this.label,
    required this.description,
    required this.isLive,
  });

  final String code;
  final String shortLabel;
  final String label;
  final String description;
  final bool isLive;
}

/// Client-side single-role appointment store shared between Preacher → Devotee
/// Profile (`Role Appointment`) and the devotee's own `Profile → Account → Role`.
///
/// Enforces the **one designation at a time** business rule.
/// Keyed by `devoteeId`. Syncs with backend appointment endpoints when
/// `USE_MOCK=false`.
class DevoteeCentreRolesNotifier
    extends Notifier<Map<String, DevoteeCentreRole>> {
  @override
  Map<String, DevoteeCentreRole> build() =>
      const <String, DevoteeCentreRole>{};

  DevoteeCentreRole? roleFor(String devoteeId, {String? uniqueId}) =>
      state[devoteeId] ?? (uniqueId != null ? state[uniqueId] : null);

  void setRole(
    String devoteeId,
    DevoteeCentreRole? role, {
    String? uniqueId,
  }) {
    final next = <String, DevoteeCentreRole>{...state};
    if (role == null) {
      next.remove(devoteeId);
      if (uniqueId != null && uniqueId.isNotEmpty) next.remove(uniqueId);
    } else {
      next[devoteeId] = role;
      if (uniqueId != null && uniqueId.isNotEmpty) next[uniqueId] = role;
    }
    state = Map<String, DevoteeCentreRole>.unmodifiable(next);
  }

  void clearRole(String devoteeId, {String? uniqueId}) =>
      setRole(devoteeId, null, uniqueId: uniqueId);
}

final devoteeCentreRolesProvider = NotifierProvider<DevoteeCentreRolesNotifier,
    Map<String, DevoteeCentreRole>>(DevoteeCentreRolesNotifier.new);
