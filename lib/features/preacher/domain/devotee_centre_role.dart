import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Centre appointment roles a Preacher can assign to a devotee.
///
/// Only [im] currently has a dedicated live backend workflow (`/im/**`) and UI.
/// [oc], [morningProgramIncharge], and [kitchenIncharge] are wired for UI
/// appointment & Profile → Role display ahead of future role dashboards.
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
    shortLabel: 'Morning Program',
    label: 'Morning Program Incharge',
    description: 'Oversees daily morning programme schedule and attendance.',
    isLive: false,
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

/// Client-side role appointment store shared between Preacher → Devotee Profile
/// (`Role Appointment`) and the devotee's own `Profile → Account → Role`.
///
/// Keyed by `devoteeId`. TODO(contract): sync with backend once role
/// appointment endpoints exist for OC, Morning Program Incharge, and Kitchen
/// Incharge.
class DevoteeCentreRolesNotifier
    extends Notifier<Map<String, Set<DevoteeCentreRole>>> {
  @override
  Map<String, Set<DevoteeCentreRole>> build() =>
      const <String, Set<DevoteeCentreRole>>{};

  Set<DevoteeCentreRole> rolesFor(String devoteeId) =>
      state[devoteeId] ?? const <DevoteeCentreRole>{};

  void setRoles(String devoteeId, Set<DevoteeCentreRole> roles) {
    state = <String, Set<DevoteeCentreRole>>{
      ...state,
      devoteeId: Set<DevoteeCentreRole>.unmodifiable(roles),
    };
  }
}

final devoteeCentreRolesProvider = NotifierProvider<DevoteeCentreRolesNotifier,
    Map<String, Set<DevoteeCentreRole>>>(DevoteeCentreRolesNotifier.new);
