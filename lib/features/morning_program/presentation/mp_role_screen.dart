import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/widgets/widgets.dart';
import '../../preacher/domain/devotee_centre_role.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';

/// Clean hairline-grouped **Profile → Account → Role** screen for Morning
/// Program Incharge (template for all future centre designations).
///
/// Contains ONLY:
/// - Identity header (role title, status dot, start date)
/// - `Appointment` group (Role Holder, Appointed By, Backup)
/// - `Actions` group (Temporary Handover / Take Back Seva, Resign Designation)
/// - `History` group (handovers & appointments)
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
      title: 'Resign Designation?',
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
        _showSnack('Morning Program seva reclaimed.');
        await _load();
      case MpError<MpHandover>(:final failure):
        _showSnack(failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Role')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: _loading
              ? const AppSkeletonList(itemCount: 3, itemHeight: 72)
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
        // Open identity header (no heavy outer box)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary.withValues(alpha: 0.14),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'MP',
                  style: context.textTheme.titleSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      main?.appointmentType.label ?? 'Morning Program Incharge',
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.semanticColors.success,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            main != null
                                ? 'Active · Since ${AppDateTimeUtils.formatDateTimeIst(main.startedAt)}'
                                : 'Active',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Grouped Section: Appointment
        const _SectionLabel('APPOINTMENT'),
        _HairlineGroup(
          children: [
            _InfoRow(
              label: 'Role Holder',
              value: main != null
                  ? '${main.devoteeName} · ${main.devoteeUniqueId}'
                  : '—',
            ),
            _InfoRow(
              label: 'Appointed By',
              value: main?.appointedByName ?? '—',
            ),
            _InfoRow(
              label: 'Backup',
              value: backup != null
                  ? '${backup.devoteeName} · ${backup.devoteeUniqueId}'
                  : 'None appointed',
              muted: backup == null,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Grouped Section: Actions
        const _SectionLabel('ACTIONS'),
        _HairlineGroup(
          children: [
            if (activeHandover != null)
              _ActionRow(
                icon: Icons.undo_rounded,
                iconColor: colorScheme.primary,
                title: 'Take Back Seva',
                subtitle: 'Currently with ${activeHandover.toDevoteeName}',
                onTap: _mutating ? null : () => _reclaimHandover(activeHandover),
              )
            else
              _ActionRow(
                icon: Icons.swap_horiz_rounded,
                iconColor: colorScheme.primary,
                title: 'Temporary Handover',
                subtitle: 'Delegate while on break or travelling',
                onTap: _mutating ? null : _sendHandover,
              ),
            _ActionRow(
              icon: Icons.exit_to_app_rounded,
              iconColor: colorScheme.error,
              titleColor: colorScheme.error,
              title: 'Resign Designation',
              subtitle: 'End appointment immediately',
              onTap: _mutating ? null : _confirmResign,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Grouped Section: History
        const _SectionLabel('HISTORY'),
        if (_appointmentHistory.isEmpty && _handovers.isEmpty)
          _HairlineGroup(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  'No history yet.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          )
        else
          _HairlineGroup(
            children: [
              for (final h in _handovers)
                _HistoryRow(
                  title: '${h.fromDevoteeName} → ${h.toDevoteeName}',
                  subtitle:
                      'Handover · ${AppDateTimeUtils.formatDateTimeIst(h.createdAt)}',
                  status: h.status.label,
                  isActive: h.status == MpHandoverStatus.active,
                ),
              for (final item in _appointmentHistory)
                _HistoryRow(
                  title: item.devoteeName,
                  subtitle:
                      'Since ${AppDateTimeUtils.formatDateTimeIst(item.startedAt)}',
                  status: item.status == 'ACTIVE' ? 'Active' : item.status,
                  isActive: item.status == 'ACTIVE',
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        text,
        style: context.textTheme.labelSmall?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _HairlineGroup extends StatelessWidget {
  const _HairlineGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: colorScheme.outlineVariant,
          width: 0.7,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.6,
                color: colorScheme.outlineVariant,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 13,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: context.textTheme.bodySmall?.copyWith(
                fontWeight: muted ? FontWeight.w500 : FontWeight.w600,
                color: muted
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.titleColor,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Color? titleColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: titleColor ?? colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.isActive,
  });

  final String title;
  final String subtitle;
  final String status;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: context.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            status,
            style: context.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: isActive
                  ? context.semanticColors.success
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
