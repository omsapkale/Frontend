import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_env.dart';
import '../../../core/config/feature_flags.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/data/auth_dtos.dart';
import '../../auth/data/auth_repository.dart';
import '../../centres/presentation/centre_detail_sheet.dart';
import '../../counsellor/data/counsellor_repository.dart';
import '../../counsellor/domain/counsellor_models.dart';
import '../../preacher/domain/devotee_centre_role.dart';
import '../../preacher/domain/preacher_models.dart';
import '../../users/data/user_repository.dart';
import '../../users/domain/user_models.dart';
import '../data/profile_dtos.dart';
import '../data/profile_repository.dart';
import '../domain/profile_models.dart';
import 'devotee_requests_card.dart';
import 'profile_controller.dart';
import 'profile_photo_picker_sheet.dart';

/// User Profile, Mobile Change OTP, Counsellor Change & Proposed Centre Transfer.
///
/// Strictly adheres to `openapi.yaml` (v0.2.0):
/// - Residence status change requests are NOT in v0.2.0, so residence status is
///   displayed read-only with a note rather than inventing endpoints.
/// - Centre transfer & centre history endpoints carry `x-proposed: true` and
///   are labelled `[Proposed]` in the UI.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileControllerProvider);
    final controller = ref.read(profileControllerProvider.notifier);

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableContentMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ProfileSectionSelector(
                selected: state.section,
                onSelected: controller.selectSection,
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.isLoading && state.profile == null)
                const AppSkeletonList(
                  itemCount: 4,
                  itemHeight: 112,
                  semanticLabel: 'Loading profile',
                )
              else if (state.errorMessage != null && state.profile == null)
                AppErrorState(
                  message: state.errorMessage!,
                  isOffline: state.isOffline,
                  onRetry: controller.refresh,
                )
              else if (state.profile != null)
                switch (state.section) {
                  ProfileSection.overview => _OverviewSection(state: state),
                  ProfileSection.requests => _RequestsSection(state: state),
                  ProfileSection.history => _HistorySection(state: state),
                },
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileSectionSelector extends StatelessWidget {
  const _ProfileSectionSelector({
    required this.selected,
    required this.onSelected,
  });

  final ProfileSection selected;
  final ValueChanged<ProfileSection> onSelected;

  @override
  Widget build(BuildContext context) {
    return AppSlidingPillTabs<ProfileSection>(
      values: ProfileSection.values,
      selected: selected,
      labelBuilder: (s) => s.label,
      onSelected: onSelected,
    );
  }
}

// =============================================================================
// 1. OVERVIEW
// =============================================================================

class _OverviewSection extends ConsumerWidget {
  const _OverviewSection({required this.state});

  final ProfileState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = state.profile!;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final themeMode = ref.watch(themeModeProvider);
    final themeController = ref.read(themeModeProvider.notifier);
    final sessionController = ref.read(sessionControllerProvider.notifier);

    final groupAccent = profile.group != null
        ? context.accentColors.forGroup(profile.group!.name)
        : context.accentColors.blue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppBentoCard(
          accent: groupAccent,
          radius: AppRadius.cardLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: groupAccent.tint,
                      border: Border.all(
                        color: groupAccent.foreground.withValues(alpha: 0.5),
                        width: 2,
                      ),
                    ),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: () {
                        final resolvedPhotoUrl =
                            AppEnv.resolveMediaUrl(profile.profilePhotoUrl);
                        final initialsFallback = Center(
                          child: Semantics(
                            label: 'Avatar initials for ${profile.fullName}',
                            child: Text(
                              profile.initials,
                              style: textTheme.titleLarge?.copyWith(
                                color: groupAccent.foreground,
                              ),
                            ),
                          ),
                        );
                        if (resolvedPhotoUrl == null ||
                            resolvedPhotoUrl.isEmpty) {
                          return initialsFallback;
                        }
                        return ClipOval(
                          child: Image.network(
                            resolvedPhotoUrl,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            semanticLabel: 'Profile photo for ${profile.fullName}',
                            errorBuilder: (_, _, _) => initialsFallback,
                          ),
                        );
                      }(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile.fullName, style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Member ID: ${profile.uniqueId}',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Consumer(
                    builder: (context, ref, _) {
                      final brightness = Theme.of(context).brightness;
                      final isDark = brightness == Brightness.dark;
                      return IconButton(
                        tooltip: isDark
                            ? 'Switch to Morning Sky (Light)'
                            : 'Switch to Kathā Night (Dark)',
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          color: colorScheme.primary,
                        ),
                        onPressed: () => ref
                            .read(themeModeProvider.notifier)
                            .toggleLightDark(brightness),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  AppStatusChip(
                    label: profile.role.label,
                    tone: AppStatusTone.info,
                    icon: Icons.badge_outlined,
                  ),
                  if (profile.isCentreHead)
                    const AppStatusChip(
                      label: 'Head Preacher',
                      tone: AppStatusTone.info,
                      icon: Icons.verified_user_outlined,
                    ),
                  AppStatusChip(
                    label: profile.accountStatus.label,
                    tone: profile.accountStatus == AccountStatus.active
                        ? AppStatusTone.success
                        : AppStatusTone.warning,
                  ),
                  AppStatusChip(
                    label: profile.residenceStatus.label,
                    tone: profile.residenceStatus ==
                            ResidenceStatus.temporarilyInactive
                        ? AppStatusTone.warning
                        : AppStatusTone.neutral,
                    icon: Icons.home_outlined,
                  ),
                ],
              ),
              const Divider(height: AppSpacing.lg),
              _ProfileInfoRow(
                icon: Icons.phone_outlined,
                label: 'Mobile',
                value: profile.mobileNumber,
              ),
              const SizedBox(height: AppSpacing.xs),
              _ProfileInfoRow(
                icon: Icons.email_outlined,
                label: 'Email',
                value: profile.email ?? 'Not provided',
              ),
              const SizedBox(height: AppSpacing.xs),
              _ProfileInfoRow(
                icon: Icons.location_city_outlined,
                label: 'Centre',
                value: profile.centre?.name ?? '—',
                onTap: profile.centre == null
                    ? null
                    : () => showCentreDetailSheet(
                          context: context,
                          ref: ref,
                          centreId: profile.centre!.id,
                        ),
              ),
              const SizedBox(height: AppSpacing.xs),
              _ProfileInfoRow(
                icon: Icons.groups_outlined,
                label: 'Sadhana Group',
                value: profile.group?.name ?? '—',
              ),
              const SizedBox(height: AppSpacing.xs),
              _ProfileInfoRow(
                icon: Icons.supervisor_account_outlined,
                label: 'Counsellor',
                value: profile.counsellor?.name ?? '—',
              ),
              const SizedBox(height: AppSpacing.xs),
              _ProfileInfoRow(
                icon: Icons.event_outlined,
                label: 'Joined',
                value: AppDateTimeUtils.formatDateFriendly(
                  AppDateTimeUtils.toIstWallClock(profile.createdAt),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Grouped "Account" section matching the clean reference settings layout
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Account',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        AppBentoCard(
          radius: AppRadius.card,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingsNavRow(
                icon: Icons.person_outline_rounded,
                label: 'Edit Profile',
                onTap: state.isMutating
                    ? null
                    : () => _showEditProfileSheet(
                          context: context,
                          profile: profile,
                        ),
              ),
              Divider(height: 1, thickness: 0.6, color: colorScheme.outlineVariant),
              _SettingsNavRow(
                icon: Icons.photo_camera_outlined,
                label: 'Change Photo',
                onTap: state.isMutating
                    ? null
                    : () => showProfilePhotoPickerSheet(
                          context: context,
                          ref: ref,
                        ),
              ),
              Divider(height: 1, thickness: 0.6, color: colorScheme.outlineVariant),
              _SettingsNavRow(
                icon: Icons.phonelink_setup_outlined,
                label: 'Change Mobile',
                trailingText: profile.mobileNumber,
                onTap: state.isMutating
                    ? null
                    : () => _showMobileChangeSheet(
                          context: context,
                          currentMobile: profile.mobileNumber,
                        ),
              ),
              Divider(height: 1, thickness: 0.6, color: colorScheme.outlineVariant),
              _SettingsNavRow(
                icon: Icons.notifications_none_rounded,
                label: 'Notifications',
                onTap: () => context.push(AppRoutes.spiritualNotificationSettingsPath),
              ),
              Consumer(
                builder: (context, ref, _) {
                  final extraRoles =
                      ref.watch(devoteeCentreRolesProvider)[profile.id] ??
                          const <DevoteeCentreRole>{};
                  final allRoles = <DevoteeCentreRole>{
                    if (profile.isIm) DevoteeCentreRole.im,
                    ...extraRoles,
                  };
                  if (allRoles.isEmpty) return const SizedBox.shrink();

                  final hasIm = allRoles.contains(DevoteeCentreRole.im);
                  final trailing = allRoles.length == 1 && hasIm
                      ? 'IM Appointment'
                      : allRoles.map((r) => r.shortLabel).join(' · ');

                  return Column(
                    children: [
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: colorScheme.outlineVariant,
                      ),
                      _SettingsNavRow(
                        icon: Icons.assignment_ind_outlined,
                        label: 'Role',
                        trailingText: trailing,
                        onTap: () {
                          if (hasIm && allRoles.length == 1) {
                            context.push(AppRoutes.imRolePath);
                            return;
                          }
                          showModalBottomSheet<void>(
                            context: context,
                            showDragHandle: true,
                            builder: (sheetCtx) => SafeArea(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  0,
                                  AppSpacing.md,
                                  AppSpacing.md,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Appointed Roles',
                                      style: sheetCtx.textTheme.titleLarge
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    for (final role in allRoles)
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          role.isLive
                                              ? Icons.verified_user_outlined
                                              : Icons.assignment_ind_outlined,
                                          color: sheetCtx.colorScheme.primary,
                                        ),
                                        title: Text(role.label),
                                        subtitle: Text(
                                          role.isLive
                                              ? role.description
                                              : '${role.description} Dedicated dashboard coming soon.',
                                        ),
                                        trailing: role.isLive
                                            ? const Icon(
                                                Icons.chevron_right_rounded,
                                              )
                                            : null,
                                        onTap: role == DevoteeCentreRole.im
                                            ? () {
                                                Navigator.of(sheetCtx).pop();
                                                context.push(
                                                  AppRoutes.imRolePath,
                                                );
                                              }
                                            : null,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Grouped "Preferences" section
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Preferences',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        AppBentoCard(
          radius: AppRadius.card,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile.adaptive(
                title: Text(
                  'Daily 9 PM IST Sadhana Reminder',
                  style: textTheme.titleSmall,
                ),
                subtitle: Text(
                  'Remind me to fill my daily Sadhana card',
                  style: textTheme.bodySmall,
                ),
                value: profile.dailySadhanaReminderEnabled,
                onChanged: state.isMutating
                    ? null
                    : (val) => ref
                        .read(profileControllerProvider.notifier)
                        .updateNotificationSettings(val),
              ),
              Divider(height: 1, thickness: 0.6, color: colorScheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.contrast_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Theme',
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          switch (themeMode) {
                            ThemeMode.system => 'System',
                            ThemeMode.light => 'Light',
                            ThemeMode.dark => 'Dark',
                          },
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppSlidingPillTabs<ThemeMode>(
                      values: ThemeMode.values,
                      selected: themeMode,
                      labelBuilder: (mode) => switch (mode) {
                        ThemeMode.system => 'System',
                        ThemeMode.light => 'Light',
                        ThemeMode.dark => 'Dark',
                      },
                      onSelected: themeController.setMode,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.bentoGap),
        AppBentoCard(
          radius: AppRadius.cardSm,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(
                Icons.lock_outline,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Residence Status (Read-Only)',
                      style: textTheme.titleSmall,
                    ),
                    Text(
                      profile.residenceStatus.label,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (kDebugMode && AppEnv.useMock) ...[
          const SizedBox(height: AppSpacing.bentoGap),
          AppBentoCard(
            radius: AppRadius.cardSm,
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              title: Text(
                'Dev Tools (Emulator Testing)',
                style: textTheme.titleSmall,
              ),
              subtitle: Text(
                'Switch mock role or verify route guards',
                style: textTheme.bodySmall,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppSecondaryButton(
                      label: 'Devotee',
                      expand: false,
                      onPressed: sessionController.useMockDevotee,
                    ),
                    AppSecondaryButton(
                      label: 'Preacher',
                      expand: false,
                      onPressed: sessionController.useMockPreacher,
                    ),
                    AppSecondaryButton(
                      label: 'IM',
                      expand: false,
                      onPressed: sessionController.useMockIm,
                    ),
                    AppSecondaryButton(
                      label: 'Pending',
                      expand: false,
                      onPressed: sessionController.useMockPending,
                    ),
                    AppSecondaryButton(
                      label: 'Rejected',
                      expand: false,
                      onPressed: sessionController.useMockRejected,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppSecondaryButton(
                      label: 'Test /preacher guard',
                      expand: false,
                      onPressed: () => context.go(AppRoutes.preacherPath),
                    ),
                    AppSecondaryButton(
                      label: 'Test /im guard',
                      expand: false,
                      onPressed: () => context.go(AppRoutes.imPath),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppPrimaryButton(
          label: 'Sign out',
          icon: Icons.logout,
          isDestructive: true,
          onPressed: () async {
            final confirm = await showAppConfirmationDialog(
              context: context,
              title: 'Sign out?',
              message: 'You will be redirected to the login screen.',
              confirmLabel: 'Sign out',
              isDestructive: true,
            );
            if (!confirm) return;
            final session = ref.read(sessionControllerProvider);
            if (session is AuthenticatedSession &&
                session.refreshToken != null) {
              await ref.read(authRepositoryProvider).logout(
                    LogoutRequestDto(refreshToken: session.refreshToken!),
                  );
            }
            sessionController.signOut();
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        AppSecondaryButton(
          label: 'Request Account Deletion',
          icon: Icons.delete_outline,
          onPressed: () async {
            final confirm = await showAppConfirmationDialog(
              context: context,
              title: 'Request Account Deletion?',
              message:
                  'Your deletion request will be sent to the Developer/Administrator. '
                  'Once processed, your personal data will be anonymised while '
                  'historical Sadhana scores are preserved.',
              confirmLabel: 'Submit Request',
              isDestructive: true,
            );
            if (!confirm || !context.mounted) return;
            final res =
                await ref.read(profileRepositoryProvider).requestAccountDeletion();
            if (!context.mounted) return;
            final message = switch (res) {
              ProfileSuccess() =>
                'Account deletion request submitted (pending admin processing).',
              ProfileError(:final failure) => failure.message,
            };
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(message)));
          },
        ),
      ],
    );
  }
}

// =============================================================================
// 2. CLEAN SELF-SERVICE REQUESTS (ALL ROLES)
// =============================================================================

String _shortReqDate(DateTime utc) {
  final ist = AppDateTimeUtils.toIstWallClock(utc);
  return AppDateTimeUtils.formatDateFriendly(
    DateTime(ist.year, ist.month, ist.day),
  ).replaceAll(RegExp(r'\s\d{4}$'), '');
}

class _RequestsSection extends ConsumerStatefulWidget {
  const _RequestsSection({required this.state});

  final ProfileState state;

  @override
  ConsumerState<_RequestsSection> createState() => _RequestsSectionState();
}

class _RequestsSectionState extends ConsumerState<_RequestsSection> {
  List<ResidenceStatusChangeItem> _residenceRequests =
      const <ResidenceStatusChangeItem>[];
  bool _onBreak = false;
  bool _mutatingLocal = false;

  @override
  void initState() {
    super.initState();
    _onBreak = ref.read(currentUserProvider)?.onBreak ?? false;
    Future<void>.microtask(_loadResidenceRequests);
  }

  Future<void> _loadResidenceRequests() async {
    if (!FeatureFlags.residenceStatusRequests) return;
    final res = await ref
        .read(userRepositoryProvider)
        .fetchMyResidenceStatusRequests();
    if (!mounted) return;
    if (res is UserSuccess<List<ResidenceStatusChangeItem>>) {
      setState(() => _residenceRequests = res.value);
    }
  }

  Future<void> _toggleBreak(bool nextValue) async {
    if (_mutatingLocal) return;
    setState(() => _mutatingLocal = true);
    final res = await ref
        .read(userRepositoryProvider)
        .toggleOnBreak(onBreak: nextValue);
    if (!mounted) return;
    setState(() => _mutatingLocal = false);
    switch (res) {
      case UserSuccess(:final value):
        setState(() => _onBreak = value.onBreak);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value.onBreak
                  ? 'On Break enabled for Seva. Sadhana continues normally.'
                  : 'On Break turned off. You are active for Seva again.',
            ),
          ),
        );
      case UserError(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
    }
  }

  Future<void> _openCreateResidenceSheet() async {
    final profile = widget.state.profile!;
    var selected = profile.residenceStatus == ResidenceStatus.activeResident
        ? ResidenceStatus.nonResident
        : ResidenceStatus.activeResident;

    final created = await showModalBottomSheet<(ResidenceStatus, String?)>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CreateResidenceRequestSheet(initialStatus: selected),
    );
    if (created == null || !mounted) return;

    setState(() => _mutatingLocal = true);
    final res = await ref
        .read(userRepositoryProvider)
        .createResidenceStatusRequest(
          requestedStatus: created.$1,
          reason: created.$2,
        );
    if (!mounted) return;
    setState(() => _mutatingLocal = false);
    switch (res) {
      case UserSuccess():
        await _loadResidenceRequests();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Residence status request sent to your current counsellor.',
            ),
          ),
        );
      case UserError(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
    }
  }

  Future<void> _showActiveRequestDetail({
    required String title,
    required String subtitle,
    required String statusLabel,
    required Color statusColor,
    required DateTime submittedAt,
    String? reason,
    String? decisionNote,
    VoidCallback? onWithdraw,
  }) async {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                statusLabel,
                style: textTheme.bodySmall?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _RequestDetailLine(label: 'Details', value: subtitle),
              _RequestDetailLine(
                label: 'Submitted',
                value: AppDateTimeUtils.formatDateTimeIst(submittedAt),
              ),
              if (reason != null && reason.isNotEmpty)
                _RequestDetailLine(label: 'Reason', value: reason),
              if (decisionNote != null && decisionNote.isNotEmpty)
                _RequestDetailLine(
                  label: 'Decision',
                  value: decisionNote,
                  valueColor: colorScheme.error,
                ),
              if (onWithdraw != null) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    side: BorderSide(color: colorScheme.error),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Withdraw Request'),
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    onWithdraw();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _withdrawResidence(ResidenceStatusChangeItem req) async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Withdraw Request?',
      message:
          'Withdraw your pending request to switch to ${req.requestedStatus.label}?',
      confirmLabel: 'Withdraw',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _mutatingLocal = true);
    final res = await ref
        .read(userRepositoryProvider)
        .withdrawResidenceStatusRequest(req.id);
    if (!mounted) return;
    setState(() => _mutatingLocal = false);
    if (res is UserSuccess<void>) {
      await _loadResidenceRequests();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          switch (res) {
            UserSuccess() => 'Residence status request withdrawn.',
            UserError(:final failure) => failure.message,
          },
        ),
      ),
    );
  }

  Future<void> _withdrawCounsellor(CounsellorChangeRequest req) async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Withdraw Request?',
      message: 'Withdraw this pending counsellor-change request?',
      confirmLabel: 'Withdraw',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final res = await ref
        .read(counsellorRepositoryProvider)
        .withdrawChangeRequest(req.id);
    if (!mounted) return;
    if (res is CounsellorSuccess<void>) {
      await ref.read(profileControllerProvider.notifier).refresh();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          switch (res) {
            CounsellorSuccess() => 'Counsellor-change request withdrawn.',
            CounsellorError(:final failure) => failure.message,
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final profile = state.profile!;
    final isIm = ref.watch(currentUserProvider)?.isIm ?? false;
    final busy = state.isMutating || _mutatingLocal;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final semantic = context.semanticColors;

    final activeRows = <Widget>[];

    // Residence Status Requests
    for (final req in _residenceRequests) {
      final isPending = req.status == 'PENDING';
      final color = isPending
          ? semantic.warning
          : req.status == 'APPROVED'
              ? semantic.success
              : colorScheme.error;
      final label = isPending
          ? 'Pending'
          : req.status == 'APPROVED'
              ? 'Approved'
              : req.status == 'REJECTED'
                  ? 'Rejected'
                  : req.status;
      activeRows.add(
        _ActiveRequestRow(
          icon: Icons.home_outlined,
          title: 'Residence Status',
          subtitle:
              '${req.requestedStatus.label} · ${_shortReqDate(req.createdAt)}',
          statusLabel: label,
          statusColor: color,
          onTap: () => _showActiveRequestDetail(
            title: 'Residence Status',
            subtitle: req.requestedStatus.label,
            statusLabel: label,
            statusColor: color,
            submittedAt: req.createdAt,
            reason: req.reason,
            decisionNote: req.decisionReason,
            onWithdraw: isPending ? () => _withdrawResidence(req) : null,
          ),
        ),
      );
    }

    // Counsellor Change Requests
    for (final req in state.counsellorRequests) {
      final targetName = req.requestedCounsellorName ??
          state.counsellorNameById(req.requestedCounsellorId);
      final (label, color) = switch (req.status) {
        CounsellorChangeStatus.pending => ('Pending', semantic.warning),
        CounsellorChangeStatus.approved => ('Approved', semantic.success),
        CounsellorChangeStatus.rejected => ('Rejected', colorScheme.error),
        CounsellorChangeStatus.withdrawn =>
          ('Withdrawn', colorScheme.onSurfaceVariant),
      };
      activeRows.add(
        _ActiveRequestRow(
          icon: Icons.supervisor_account_outlined,
          title: 'Counsellor Change',
          subtitle: '$targetName · ${_shortReqDate(req.createdAt)}',
          statusLabel: label,
          statusColor: color,
          onTap: () => _showActiveRequestDetail(
            title: 'Counsellor Change',
            subtitle: targetName,
            statusLabel: label,
            statusColor: color,
            submittedAt: req.createdAt,
            reason: req.reason,
            decisionNote: req.decisionReason,
            onWithdraw: req.status == CounsellorChangeStatus.pending
                ? () => _withdrawCounsellor(req)
                : null,
          ),
        ),
      );
    }

    // Centre Transfer Requests
    for (final req in state.transferRequests) {
      final route =
          '${state.centreNameById(req.sourceCentreId)} → ${state.centreNameById(req.destinationCentreId)}';
      final (label, color) = switch (req.status) {
        CentreTransferStatus.pendingCurrentCounsellor ||
        CentreTransferStatus.pendingDestinationPreacher =>
          ('Pending', semantic.warning),
        CentreTransferStatus.approved => ('Approved', semantic.success),
        CentreTransferStatus.rejected => ('Rejected', colorScheme.error),
      };
      activeRows.add(
        _ActiveRequestRow(
          icon: Icons.swap_horiz_rounded,
          title: 'Centre Transfer',
          subtitle: '$route · ${_shortReqDate(req.createdAt)}',
          statusLabel: label,
          statusColor: color,
          onTap: () => _showActiveRequestDetail(
            title: 'Centre Transfer',
            subtitle: route,
            statusLabel: req.status.label,
            statusColor: color,
            submittedAt: req.createdAt,
            reason: req.reason,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card 1: Compact Pause Seva (On Break) toggle
        if (FeatureFlags.userOnBreak && !isIm) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.pause_rounded,
                    size: 20,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pause Seva (On Break)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Sadhana continues normally',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: _onBreak,
                  onChanged: busy ? null : _toggleBreak,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Card 2: Grouped New Request actions
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'New Request',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: colorScheme.outlineVariant,
              width: 0.7,
            ),
          ),
          child: Column(
            children: [
              if (FeatureFlags.residenceStatusRequests) ...[
                _NewRequestRow(
                  icon: Icons.home_outlined,
                  title: 'Residence Status',
                  subtitle: profile.residenceStatus.label,
                  onTap: busy ? null : _openCreateResidenceSheet,
                ),
                Divider(
                  height: 1,
                  thickness: 0.6,
                  indent: 64,
                  color: colorScheme.outlineVariant,
                ),
              ],
              _NewRequestRow(
                icon: Icons.supervisor_account_outlined,
                title: 'Counsellor Change',
                subtitle: profile.counsellor?.name ?? 'Unassigned',
                onTap: busy
                    ? null
                    : () => _showCounsellorChangeSheet(
                          context: context,
                          currentCounsellorId: profile.counsellor?.id,
                          counsellors: state.counsellors,
                        ),
              ),
              Divider(
                height: 1,
                thickness: 0.6,
                indent: 64,
                color: colorScheme.outlineVariant,
              ),
              _NewRequestRow(
                icon: Icons.swap_horiz_rounded,
                title: 'Centre Transfer',
                subtitle: profile.centre?.name ?? 'Current centre',
                onTap: busy
                    ? null
                    : () => _showCentreTransferSheet(
                          context: context,
                          currentCentreId: profile.centre?.id,
                          centres: state.centres,
                        ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Card 3: Compact Active Requests list (zero giant empty states)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'Active Requests · ${activeRows.length}',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (activeRows.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: Text(
              'No active requests',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < activeRows.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 0.6,
                      indent: 64,
                      color: colorScheme.outlineVariant,
                    ),
                  activeRows[i],
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _NewRequestRow extends StatelessWidget {
  const _NewRequestRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: colorScheme.onSurface),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveRequestRow extends StatelessWidget {
  const _ActiveRequestRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.statusColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String statusLabel;
  final Color statusColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: statusColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              statusLabel,
              style: textTheme.labelSmall?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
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

class _RequestDetailLine extends StatelessWidget {
  const _RequestDetailLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateResidenceRequestSheet extends StatefulWidget {
  const _CreateResidenceRequestSheet({required this.initialStatus});

  final ResidenceStatus initialStatus;

  @override
  State<_CreateResidenceRequestSheet> createState() =>
      _CreateResidenceRequestSheetState();
}

class _CreateResidenceRequestSheetState
    extends State<_CreateResidenceRequestSheet> {
  late ResidenceStatus _selected;
  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = widget.initialStatus;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Residence Status Request',
                style: context.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Sent to your current counsellor for approval.',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final status in ResidenceStatus.values)
                    ChoiceChip(
                      label: Text(status.label),
                      selected: _selected == status,
                      onSelected: (_) => setState(() => _selected = status),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Reason (Optional)',
                controller: _reasonController,
                maxLength: 500,
                maxLines: 3,
                minLines: 2,
                hintText: 'Why are you requesting this change?',
              ),
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'Submit Request',
                onPressed: () => Navigator.of(context).pop(
                  (_selected, _reasonController.text.trim()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3. HISTORY
// =============================================================================

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.state});

  final ProfileState state;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Account Audit History', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        if (state.history.isEmpty)
          const AppEmptyState(
            icon: Icons.history_outlined,
            title: 'No account history yet',
            message: 'Profile, group, and counsellor changes will appear here.',
          )
        else
          _AuditHistoryList(items: state.history),
        const SizedBox(height: AppSpacing.lg),
        Text('Centre Membership History [Proposed]', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        if (state.centreHistory.isEmpty)
          const AppEmptyState(
            icon: Icons.location_city_outlined,
            title: 'No centre history yet',
            message: 'Historical centre memberships and transfers appear here.',
          )
        else
          _AuditHistoryList(items: state.centreHistory),
      ],
    );
  }
}

class _AuditHistoryList extends StatelessWidget {
  const _AuditHistoryList({required this.items});

  final List<AuditHistoryItem> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) {
        final item = items[index];
        return AppBentoCard(
          radius: AppRadius.cardSm,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.action.replaceAll('_', ' '),
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                AppDateTimeUtils.formatDateTimeIst(item.timestamp),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (item.previousValue != null || item.newValue != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  item.previousValue != null
                      ? '${item.previousValue} → ${item.newValue ?? '—'}'
                      : (item.newValue ?? '—'),
                  style: textTheme.bodyMedium,
                ),
              ],
              if (item.actorName != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'By: ${item.actorName}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (item.reason != null && item.reason!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Reason: ${item.reason}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// BOTTOM SHEETS
// =============================================================================

Future<void> _showEditProfileSheet({
  required BuildContext context,
  required UserProfile profile,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _EditProfileSheet(profile: profile),
  );
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _photoUrlController;
  bool _isSubmitting = false;
  String? _submitError;
  Map<String, String> _fieldErrors = const <String, String>{};

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.fullName);
    _emailController = TextEditingController(text: widget.profile.email ?? '');
    _photoUrlController = TextEditingController(
      text: widget.profile.profilePhotoUrl ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _photoUrlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _submitError = null;
      _fieldErrors = const <String, String>{};
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final result =
        await ref.read(profileControllerProvider.notifier).updateProfile(
              UpdateUserProfileRequestDto(
                fullName: _nameController.text.trim(),
                email: _emailController.text.trim(),
                profilePhotoUrl: _photoUrlController.text.trim(),
              ),
            );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case ProfileSuccess():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully.')),
        );
      case ProfileError(:final failure):
        setState(() {
          _submitError = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit Profile', style: context.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Only name, email, and photo URL can be edited. Role, Member ID, '
                'centre, counsellor, and residence status are protected.',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Full Name',
                isRequired: true,
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                errorText: _fieldErrors['fullName'],
                enabled: !_isSubmitting,
                validator: (value) {
                  final t = value?.trim() ?? '';
                  if (t.length < 2) {
                    return 'Full name must be at least 2 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Email Address',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                errorText: _fieldErrors['email'],
                enabled: !_isSubmitting,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Profile Photo URL (Optional)',
                controller: _photoUrlController,
                keyboardType: TextInputType.url,
                helperText:
                    'Supports JPEG/PNG/WebP up to 5 MB via backend upload (picker TBD).',
                enabled: !_isSubmitting,
              ),
              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _submitError!,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'Save Profile',
                icon: Icons.check,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showMobileChangeSheet({
  required BuildContext context,
  required String currentMobile,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MobileChangeSheet(currentMobile: currentMobile),
  );
}

class _MobileChangeSheet extends ConsumerStatefulWidget {
  const _MobileChangeSheet({required this.currentMobile});

  final String currentMobile;

  @override
  ConsumerState<_MobileChangeSheet> createState() => _MobileChangeSheetState();
}

class _MobileChangeSheetState extends ConsumerState<_MobileChangeSheet> {
  final _mobileController = TextEditingController();
  final _otpController = TextEditingController();
  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;
  bool _otpSent = false;
  bool _isSubmitting = false;
  String? _error;
  Map<String, String> _fieldErrors = const <String, String>{};

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _mobileController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  String get _fullMobile => '+91${_mobileController.text.trim()}';

  Future<void> _requestOtp() async {
    if (_isSubmitting) return;
    setState(() {
      _error = null;
      _fieldErrors = const <String, String>{};
    });
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(_mobileController.text.trim())) {
      setState(() {
        _fieldErrors = const <String, String>{
          'newMobileNumber': 'Enter a valid 10-digit Indian mobile number.',
        };
      });
      return;
    }

    setState(() => _isSubmitting = true);
    final result = await ref
        .read(profileControllerProvider.notifier)
        .requestMobileChange(
          MobileChangeRequestDto(newMobileNumber: _fullMobile),
        );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case ProfileSuccess(:final value):
        setState(() => _otpSent = true);
        _startCooldown(value.resendAfterSeconds);
      case ProfileError(:final failure):
        setState(() {
          _error = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  Future<void> _verifyOtp() async {
    if (_isSubmitting) return;
    setState(() {
      _error = null;
      _fieldErrors = const <String, String>{};
    });
    final otp = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _fieldErrors = const <String, String>{
          'otp': 'Enter the 6-digit OTP.',
        };
      });
      return;
    }

    setState(() => _isSubmitting = true);
    final result = await ref
        .read(profileControllerProvider.notifier)
        .verifyMobileChange(
          MobileChangeVerifyRequestDto(
            newMobileNumber: _fullMobile,
            otp: otp,
          ),
        );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case ProfileSuccess():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mobile number updated successfully.')),
        );
      case ProfileError(:final failure):
        setState(() {
          _error = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final textTheme = context.textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Change Mobile Number', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Current: ${widget.currentMobile}. OTP expires in 5 minutes with '
              'a 45-second resend cooldown.',
              style: textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'New Mobile Number (+91)',
              isRequired: true,
              controller: _mobileController,
              keyboardType: TextInputType.phone,
              hintText: '9876543211',
              prefixIcon: const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [Text('+91')],
                ),
              ),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              enabled: !_isSubmitting && !_otpSent,
              errorText: _fieldErrors['newMobileNumber'],
            ),
            if (_otpSent) ...[
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: '6-Digit OTP',
                isRequired: true,
                controller: _otpController,
                keyboardType: TextInputType.number,
                hintText: '123456',
                helperText: 'Demo OTP: 123456 • Unlimited retries allowed.',
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                enabled: !_isSubmitting,
                errorText: _fieldErrors['otp'],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (!_otpSent)
              AppPrimaryButton(
                label: 'Send OTP',
                icon: Icons.sms_outlined,
                isLoading: _isSubmitting,
                onPressed: _requestOtp,
              )
            else ...[
              AppPrimaryButton(
                label: 'Verify & Update Mobile',
                icon: Icons.verified_outlined,
                isLoading: _isSubmitting,
                onPressed: _verifyOtp,
              ),
              const SizedBox(height: AppSpacing.xs),
              AppSecondaryButton(
                label: _cooldownSeconds > 0
                    ? 'Resend OTP in ${_cooldownSeconds}s'
                    : 'Resend OTP',
                onPressed:
                    (_cooldownSeconds > 0 || _isSubmitting) ? null : _requestOtp,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _showCounsellorChangeSheet({
  required BuildContext context,
  required String? currentCounsellorId,
  required List<ProfileCounsellorSummary> counsellors,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CounsellorChangeSheet(
      currentCounsellorId: currentCounsellorId,
      counsellors: counsellors,
    ),
  );
}

class _CounsellorChangeSheet extends ConsumerStatefulWidget {
  const _CounsellorChangeSheet({
    required this.currentCounsellorId,
    required this.counsellors,
  });

  final String? currentCounsellorId;
  final List<ProfileCounsellorSummary> counsellors;

  @override
  ConsumerState<_CounsellorChangeSheet> createState() =>
      _CounsellorChangeSheetState();
}

class _CounsellorChangeSheetState
    extends ConsumerState<_CounsellorChangeSheet> {
  final _reasonController = TextEditingController();
  String? _selectedId;
  bool _isSubmitting = false;
  String? _error;
  Map<String, String> _fieldErrors = const <String, String>{};

  @override
  void initState() {
    super.initState();
    final eligible = widget.counsellors
        .where((c) => c.id != widget.currentCounsellorId)
        .toList(growable: false);
    if (eligible.isNotEmpty) _selectedId = eligible.first.id;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || _selectedId == null) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
      _fieldErrors = const <String, String>{};
    });
    final reason = _reasonController.text.trim();
    final result = await ref
        .read(profileControllerProvider.notifier)
        .requestCounsellorChange(
          CounsellorChangeRequestCreateDto(
            requestedCounsellorId: _selectedId!,
            reason: reason.isEmpty ? null : reason,
          ),
        );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case ProfileSuccess():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Request sent to your current counsellor for approval.',
            ),
          ),
        );
      case ProfileError(:final failure):
        setState(() {
          _error = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final options = widget.counsellors
        .where((c) => c.id != widget.currentCounsellorId)
        .toList(growable: false);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Request Counsellor Change', style: context.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Only your current counsellor can approve or reject this request.',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _selectedId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'New Counsellor *',
                errorText: _fieldErrors['requestedCounsellorId'],
              ),
              items: [
                for (final c in options)
                  DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(
                      c.centreName != null ? '${c.name} (${c.centreName})' : c.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _isSubmitting
                  ? null
                  : (v) => setState(() => _selectedId = v),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Reason (Optional)',
              controller: _reasonController,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              enabled: !_isSubmitting,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'Submit Request',
              icon: Icons.send_outlined,
              isLoading: _isSubmitting,
              onPressed: _selectedId == null ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showCentreTransferSheet({
  required BuildContext context,
  required String? currentCentreId,
  required List<ProfileCentreSummary> centres,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CentreTransferSheet(
      currentCentreId: currentCentreId,
      centres: centres,
    ),
  );
}

class _CentreTransferSheet extends ConsumerStatefulWidget {
  const _CentreTransferSheet({
    required this.currentCentreId,
    required this.centres,
  });

  final String? currentCentreId;
  final List<ProfileCentreSummary> centres;

  @override
  ConsumerState<_CentreTransferSheet> createState() =>
      _CentreTransferSheetState();
}

class _CentreTransferSheetState extends ConsumerState<_CentreTransferSheet> {
  final _reasonController = TextEditingController();
  String? _selectedId;
  bool _isSubmitting = false;
  String? _error;
  Map<String, String> _fieldErrors = const <String, String>{};

  @override
  void initState() {
    super.initState();
    final eligible = widget.centres
        .where((c) => c.id != widget.currentCentreId)
        .toList(growable: false);
    if (eligible.isNotEmpty) _selectedId = eligible.first.id;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || _selectedId == null) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
      _fieldErrors = const <String, String>{};
    });
    final reason = _reasonController.text.trim();
    final result = await ref
        .read(profileControllerProvider.notifier)
        .requestCentreTransfer(
          CentreTransferRequestCreateDto(
            destinationCentreId: _selectedId!,
            reason: reason.isEmpty ? null : reason,
          ),
        );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case ProfileSuccess():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Centre transfer request submitted (awaiting current counsellor first).',
            ),
          ),
        );
      case ProfileError(:final failure):
        setState(() {
          _error = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final options = widget.centres
        .where((c) => c.id != widget.currentCentreId)
        .toList(growable: false);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Request Centre Transfer [Proposed]',
                style: context.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Requires two mandatory approvals: your current counsellor and a '
              'designated preacher of the destination centre.',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _selectedId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Destination Centre *',
                errorText: _fieldErrors['destinationCentreId'],
              ),
              items: [
                for (final c in options)
                  DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(c.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _isSubmitting
                  ? null
                  : (v) => setState(() => _selectedId = v),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Reason (Optional)',
              controller: _reasonController,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              enabled: !_isSubmitting,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'Submit Transfer Request',
              icon: Icons.send_outlined,
              isLoading: _isSubmitting,
              onPressed: _selectedId == null ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: 2,
            children: [
              Text(
                '$label:',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(value, style: textTheme.bodyMedium),
            ],
          ),
        ),
        if (onTap != null)
          Icon(Icons.info_outline, size: 18, color: colorScheme.primary),
      ],
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.xs),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: row,
      ),
    );
  }
}

class _SettingsNavRow extends StatelessWidget {
  const _SettingsNavRow({
    required this.icon,
    required this.label,
    this.trailingText,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? trailingText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: colorScheme.onSurface),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (trailingText != null)
                    Text(
                      trailingText!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
