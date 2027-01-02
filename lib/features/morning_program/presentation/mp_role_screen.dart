import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/widgets/widgets.dart';
import '../../preacher/domain/devotee_centre_role.dart';
import '../../../core/session/session_controller.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';

/// Dedicated **Profile → Account → Role** screen for Morning Program Incharge.
///
/// Mirrors [ImRoleScreen]: shows ONLY appointment metadata, temporary handover
/// controls, resign action, and history — never the full Attendance workspace
/// (which lives in the dedicated `MP` bottom-nav tab).
class MpRoleScreen extends ConsumerStatefulWidget {
  const MpRoleScreen({super.key});

  @override
  ConsumerState<MpRoleScreen> createState() => _MpRoleScreenState();
}

class _MpRoleScreenState extends ConsumerState<MpRoleScreen> {
  MpCurrentAppointments? _current;
  List<MpAppointment> _appointmentHistory = const [];
  List<MpHandover> _handovers = const [];
  List<MpDevoteeDayRow> _eligibleTargets = const [];
  bool _loading = true;
  bool _mutating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(morningProgramRepositoryProvider);
    final today = AppDateTimeUtils.toIstWallClock(
      ref.read(serverClockProvider).nowUtc(),
    );
    final currentRes = await repo.fetchCurrentAppointments();
    final historyRes = await repo.fetchAppointmentHistory();
    final handoverRes = await repo.fetchHandovers();
    final sheetRes = await repo.fetchAttendanceSheet(
      date: DateTime(today.year, today.month, today.day),
    );

    if (!mounted) return;
    if (currentRes is MpError<MpCurrentAppointments>) {
      setState(() {
        _error = currentRes.failure.message;
        _loading = false;
      });
      return;
    }

    setState(() {
      _current = (currentRes as MpSuccess<MpCurrentAppointments>).data;
      if (historyRes is MpSuccess<List<MpAppointment>>) {
        _appointmentHistory = historyRes.data;
      }
      if (handoverRes is MpSuccess<List<MpHandover>>) {
        _handovers = handoverRes.data;
      }
      if (sheetRes is MpSuccess<MpAttendanceSheet>) {
        _eligibleTargets = sheetRes.data.rows
            .where((r) => !r.isSelfRow && !r.onBreakSnapshot)
            .toList(growable: false);
      }
      _loading = false;
    });
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _confirmResign() async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Resign as MP Incharge?',
      message:
          'Your active Morning Program Incharge designation will end immediately. '
          'You will return to a regular devotee account until a preacher appoints a new designation.',
      confirmLabel: 'Resign',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    final user = ref.read(currentUserProvider);
    if (user != null) {
      ref
          .read(devoteeCentreRolesProvider.notifier)
          .clearRole(user.id, uniqueId: user.uniqueId);
    }
    _showSnack('Morning Program Incharge designation ended.');
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _sendHandover() async {
    if (_eligibleTargets.isEmpty) {
      _showSnack('No eligible residents available for handover.');
      return;
    }
    final picked = await showModalBottomSheet<MpDevoteeDayRow>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                'Select Resident Devotee',
                style: ctx.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final r in _eligibleTargets)
              ListTile(
                title: Text(r.devoteeName),
                subtitle: Text('${r.groupName} • ${r.uniqueId}'),
                onTap: () => Navigator.of(ctx).pop(r),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;

    setState(() => _mutating = true);
    final res = await ref
        .read(morningProgramRepositoryProvider)
        .createHandover(toDevoteeId: picked.devoteeId);
    if (!mounted) return;
    setState(() => _mutating = false);

    switch (res) {
      case MpSuccess<MpHandover>():
        _showSnack('Handover active with ${picked.devoteeName}.');
        await _load();
      case MpError<MpHandover>(:final failure):
        _showSnack(failure.message);
    }
  }

  Future<void> _reclaimHandover(MpHandover handover) async {
    setState(() => _mutating = true);
    final res = await ref
        .read(morningProgramRepositoryProvider)
        .reclaimHandover(handover.id);
    if (!mounted) return;
    setState(() => _mutating = false);

    switch (res) {
      case MpSuccess<MpHandover>():
        _showSnack('MP Incharge seva reclaimed.');
        await _load();
      case MpError<MpHandover>(:final failure):
        _showSnack(failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MP Role')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: _loading
              ? const AppSkeletonList(itemCount: 2, itemHeight: 140)
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: AppSpacing.md),
                            AppPrimaryButton(
                              label: 'Retry',
                              icon: Icons.refresh_rounded,
                              onPressed: _load,
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildContent(context),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final main = _current?.main;
    final backup = _current?.backup;
    final activeHandover = _current?.activeHandover;
    final colorScheme = context.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Appointment Metadata Card (mirrors ImAppointmentSection)
        AppBentoCard(
          radius: AppRadius.card,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'MP Incharge Appointment',
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (main != null)
                    const AppStatusChip(
                      label: 'Active',
                      tone: AppStatusTone.success,
                      icon: Icons.verified_user_outlined,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Active resident devotees only, appointed by a preacher of the same centre. '
                'One designation at a time; continues normal Sevas and records own attendance.',
                style: context.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (main != null) ...[
                const SizedBox(height: AppSpacing.md),
                _MetaRow(
                  icon: Icons.person_outline,
                  label: 'Role Holder',
                  value: '${main.devoteeName} (${main.devoteeUniqueId})',
                ),
                const SizedBox(height: 8),
                _MetaRow(
                  icon: Icons.badge_outlined,
                  label: 'Slot Type',
                  value: main.appointmentType.label,
                ),
                const SizedBox(height: 8),
                _MetaRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Appointed On',
                  value: AppDateTimeUtils.formatDateTimeIst(main.startedAt),
                ),
                const SizedBox(height: 8),
                _MetaRow(
                  icon: Icons.supervisor_account_outlined,
                  label: 'Appointed By',
                  value: main.appointedByName,
                ),
                const SizedBox(height: 8),
                _MetaRow(
                  icon: Icons.group_add_outlined,
                  label: 'Backup MP Incharge',
                  value: backup != null
                      ? '${backup.devoteeName} (${backup.devoteeUniqueId})'
                      : 'None appointed',
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppSecondaryButton(
                label: 'Resign as MP Incharge',
                icon: Icons.exit_to_app_outlined,
                isLoading: _mutating,
                onPressed: _confirmResign,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 2. Temporary Handover Card
        AppBentoCard(
          radius: AppRadius.card,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Temporary Handover',
                style: context.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (activeHandover != null) ...[
                Text(
                  'Currently delegated to ${activeHandover.toDevoteeName}. '
                  'You can take back the seva anytime.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Take Back Seva',
                  icon: Icons.undo_rounded,
                  isLoading: _mutating,
                  onPressed: () => _reclaimHandover(activeHandover),
                ),
              ] else ...[
                Text(
                  'Going on break or travelling? Request any eligible active resident devotee '
                  '(with no existing designation) to record Morning Program attendance temporarily.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Send Handover Request',
                  icon: Icons.swap_horiz_rounded,
                  isLoading: _mutating,
                  onPressed: _sendHandover,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3. Handover History
        Text(
          'Handover History',
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (_handovers.isEmpty)
          AppBentoCard(
            radius: AppRadius.cardSm,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'No handover requests yet.',
              style: context.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final h in _handovers)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppBentoCard(
                radius: AppRadius.cardSm,
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${h.fromDevoteeName} → ${h.toDevoteeName}',
                            style: context.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            AppDateTimeUtils.formatDateTimeIst(h.createdAt),
                            style: context.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppStatusChip(
                      label: h.status.label,
                      tone: h.status == MpHandoverStatus.active
                          ? AppStatusTone.success
                          : AppStatusTone.neutral,
                    ),
                  ],
                ),
              ),
            ),

        // 4. Appointment History
        if (_appointmentHistory.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Appointment History',
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in _appointmentHistory)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppBentoCard(
                radius: AppRadius.cardSm,
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.devoteeName,
                            style: context.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${item.appointmentType.label} • Since '
                            '${AppDateTimeUtils.formatDateTimeIst(item.startedAt)}',
                            style: context.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppStatusChip(
                      label: item.status,
                      tone: item.status == 'ACTIVE'
                          ? AppStatusTone.success
                          : AppStatusTone.neutral,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: context.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: context.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
