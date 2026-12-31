import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/screen_tour_overlay.dart';
import '../../features/preacher/domain/devotee_centre_role.dart';
import '../constants/app_tokens.dart';
import '../session/session_controller.dart';
import '../session/session_models.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../../shared/widgets/app_floating_nav_bar.dart';
import 'app_routes.dart';

/// Describes a single primary destination in the adaptive navigation shell.
class ShellDestination {
  const ShellDestination({
    required this.branchIndex,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.tooltip,
  });

  final int branchIndex;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String tooltip;
}

/// Returns the visible primary destinations for [role], [isIm], and
/// [isMpIncharge] (strictly <= 5).
List<ShellDestination> destinationsForRole(
  UserRole role, {
  bool isIm = false,
  bool isMpIncharge = false,
}) {
  final base = <ShellDestination>[
    const ShellDestination(
      branchIndex: AppRoutes.branchSadhana,
      label: 'Sadhana',
      icon: Icons.self_improvement_outlined,
      selectedIcon: Icons.self_improvement,
      tooltip: 'Daily Sadhana tracking',
    ),
    const ShellDestination(
      branchIndex: AppRoutes.branchSeva,
      label: 'Seva',
      icon: Icons.volunteer_activism_outlined,
      selectedIcon: Icons.volunteer_activism,
      tooltip: 'Seva roster and requests',
    ),
    const ShellDestination(
      branchIndex: AppRoutes.branchLeaderboards,
      label: 'Ranks',
      icon: Icons.leaderboard_outlined,
      selectedIcon: Icons.leaderboard,
      tooltip: 'Leaderboards',
    ),
  ];

  if (role == UserRole.preacher) {
    base.add(
      const ShellDestination(
        branchIndex: AppRoutes.branchPreacher,
        label: 'Preacher',
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups,
        tooltip: 'Preacher monitoring and approvals',
      ),
    );
  } else if (isMpIncharge) {
    base.add(
      const ShellDestination(
        branchIndex: AppRoutes.branchMpIncharge,
        label: 'MP',
        icon: Icons.wb_twilight_outlined,
        selectedIcon: Icons.wb_twilight,
        tooltip: 'Morning Program attendance',
      ),
    );
  } else {
    // Devotees & IM users keep Profile in the bottom bar (2 + (+) + 2) since
    // IM Seva management now lives cleanly inside the Seva tab.
    base.add(
      const ShellDestination(
        branchIndex: AppRoutes.branchProfile,
        label: 'Profile',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        tooltip: 'Profile and settings',
      ),
    );
  }

  return base;
}

/// Adaptive navigation shell:
/// - Compact (`< 600 dp`): Bottom `NavigationBar` (max 5 items).
/// - Medium (`600–840 dp`): Compact `NavigationRail`.
/// - Expanded (`> 840 dp`): Extended `NavigationRail`.
///
/// Pressing the Android back button on any non-home tab returns to `Sadhana`
/// instead of exiting the app unexpectedly.
class AdaptiveAppShell extends ConsumerStatefulWidget {
  const AdaptiveAppShell({
    super.key,
    required this.currentBranchIndex,
    required this.onSelectBranch,
    required this.onOpenNotifications,
    required this.child,
  });

  final int currentBranchIndex;
  final ValueChanged<int> onSelectBranch;
  final VoidCallback onOpenNotifications;
  final Widget child;

  @override
  ConsumerState<AdaptiveAppShell> createState() => _AdaptiveAppShellState();
}

class _AdaptiveAppShellState extends ConsumerState<AdaptiveAppShell> {
  final ValueNotifier<bool> _isScrolled = ValueNotifier<bool>(false);
  bool _pendingScrollValue = false;
  bool _scrollUpdateScheduled = false;

  @override
  void dispose() {
    _isScrolled.dispose();
    super.dispose();
  }

  void _scheduleScrolledUpdate(bool next) {
    _pendingScrollValue = next;
    if (_scrollUpdateScheduled) return;
    _scrollUpdateScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scrollUpdateScheduled = false;
      if (!mounted) return;
      if (_isScrolled.value != _pendingScrollValue) {
        _isScrolled.value = _pendingScrollValue;
      }
    });
  }

  @override
  void didUpdateWidget(covariant AdaptiveAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentBranchIndex != widget.currentBranchIndex) {
      _scheduleScrolledUpdate(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentBranchIndex = widget.currentBranchIndex;
    final onSelectBranch = widget.onSelectBranch;
    final onOpenNotifications = widget.onOpenNotifications;
    final child = widget.child;

    final user = ref.watch(currentUserProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final rolesMap = ref.watch(devoteeCentreRolesProvider);
    final assignedRole = user == null
        ? null
        : (rolesMap[user.id] ?? rolesMap[user.uniqueId]);
    final isMpIncharge =
        assignedRole == DevoteeCentreRole.morningProgramIncharge;
    final destinations = destinationsForRole(
      user?.role ?? UserRole.devotee,
      isIm: user?.isIm ?? false,
      isMpIncharge: isMpIncharge,
    );

    final showTopRightProfile =
        user?.role == UserRole.preacher || isMpIncharge;
    final isOnProfile = currentBranchIndex == AppRoutes.branchProfile;
    final hasFullBleedHero = !isOnProfile &&
        (currentBranchIndex == AppRoutes.branchSadhana ||
            currentBranchIndex == AppRoutes.branchSeva ||
            currentBranchIndex == AppRoutes.branchLeaderboards ||
            currentBranchIndex == AppRoutes.branchPreacher ||
            currentBranchIndex == AppRoutes.branchMpIncharge);
    final foundIndex = destinations
        .indexWhere((d) => d.branchIndex == currentBranchIndex);
    final selectedIndex = foundIndex >= 0 ? foundIndex : 0;
    final currentTitle = isOnProfile ? 'Profile' : destinations[selectedIndex].label;

    final windowSize = context.windowSize;
    final useRail = windowSize != AppWindowSize.compact;
    final extendRail = windowSize == AppWindowSize.expanded;

    return PopScope(
      canPop: currentBranchIndex == AppRoutes.branchSadhana,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentBranchIndex != AppRoutes.branchSadhana) {
          onSelectBranch(AppRoutes.branchSadhana);
        }
      },
      child: Scaffold(
        extendBodyBehindAppBar: hasFullBleedHero,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: ValueListenableBuilder<bool>(
            valueListenable: _isScrolled,
            builder: (context, isScrolled, _) {
              final useTransparentBar = hasFullBleedHero && !isScrolled;
              return AppBar(
                title: Text(
                  currentTitle,
                  style: useTransparentBar
                      ? context.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 12),
                          ],
                        )
                      : null,
                ),
                backgroundColor: useTransparentBar
                    ? Colors.transparent
                    : context.semanticColors.background,
                foregroundColor: useTransparentBar
                    ? Colors.white
                    : context.colorScheme.onSurface,
                elevation: 0,
                scrolledUnderElevation: 0,
                bottom: hasFullBleedHero && isScrolled
                    ? PreferredSize(
                        preferredSize: const Size.fromHeight(0.6),
                        child: Divider(
                          height: 0.6,
                          thickness: 0.6,
                          color: context.colorScheme.outlineVariant,
                        ),
                      )
                    : null,
                flexibleSpace: useTransparentBar
                    ? const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x9907111F),
                              Color(0x0007111F),
                            ],
                          ),
                        ),
                      )
                    : null,
                actions: [
                  IconButton(
                    tooltip: 'Tour this screen',
                    icon: const Icon(Icons.help_outline_rounded),
                    onPressed: () => showScreenTour(
                      context: context,
                      screenTitle: currentTitle,
                      steps: tourStepsForBranch(
                        isOnProfile
                            ? AppRoutes.branchProfile
                            : currentBranchIndex,
                      ),
                    ),
                  ),
                  _NotificationsActionButton(
                    unreadCount: unreadCount,
                    onPressed: onOpenNotifications,
                  ),
                  if (showTopRightProfile) ...[
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: Tooltip(
                        message: 'Profile and settings',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => onSelectBranch(AppRoutes.branchProfile),
                          child: CircleAvatar(
                            radius: 17,
                            backgroundColor: isOnProfile
                                ? context.accentColors.blue.foreground
                                : context.colorScheme.surfaceContainerHighest,
                            child: Text(
                              (user?.fullName.isNotEmpty ?? false)
                                  ? user!.fullName.trim()[0].toUpperCase()
                                  : 'P',
                              style: context.textTheme.labelLarge?.copyWith(
                                color: isOnProfile
                                    ? Colors.white
                                    : context.colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else
                    const SizedBox(width: AppSpacing.xs),
                ],
              );
            },
          ),
        ),
        body: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.axis == Axis.vertical &&
                notification is ScrollUpdateNotification) {
              _scheduleScrolledUpdate(notification.metrics.pixels > 40);
            }
            return false;
          },
          child: SafeArea(
            top: false,
            child: useRail
              ? Row(
                  children: [
                    NavigationRail(
                      extended: extendRail,
                      selectedIndex: selectedIndex,
                      labelType: extendRail
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      onDestinationSelected: (index) =>
                          onSelectBranch(destinations[index].branchIndex),
                      destinations: [
                        for (final dest in destinations)
                          NavigationRailDestination(
                            icon: Icon(dest.icon),
                            selectedIcon: Icon(dest.selectedIcon),
                            label: Text(dest.label),
                          ),
                      ],
                    ),
                    VerticalDivider(
                      color: context.colorScheme.outlineVariant,
                    ),
                    Expanded(child: child),
                  ],
                )
              : child,
          ),
        ),
        bottomNavigationBar: useRail
            ? null
            : AppFloatingNavBar(
                selectedIndex: (showTopRightProfile && isOnProfile)
                    ? -1
                    : selectedIndex,
                onSelected: (index) =>
                    onSelectBranch(destinations[index].branchIndex),
                onCenterAction: () => context.push(AppRoutes.sadhanaLogPath),
                items: [
                  for (final dest in destinations)
                    AppFloatingNavItem(
                      label: dest.label,
                      icon: dest.icon,
                      selectedIcon: dest.selectedIcon,
                      tooltip: dest.tooltip,
                    ),
                ],
              ),
      ),
    );
  }
}

class _NotificationsActionButton extends StatelessWidget {
  const _NotificationsActionButton({
    required this.unreadCount,
    required this.onPressed,
  });

  final int unreadCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final semanticLabel = unreadCount > 0
        ? 'Notifications, $unreadCount unread'
        : 'Notifications';

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: IconButton(
        tooltip: semanticLabel,
        onPressed: onPressed,
        icon: Badge(
          isLabelVisible: unreadCount > 0,
          label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
          child: const Icon(Icons.notifications_outlined),
        ),
      ),
    );
  }
}
