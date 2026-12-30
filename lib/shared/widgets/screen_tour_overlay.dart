import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/router/app_routes.dart';

/// A single step inside a contextual per-screen tour.
@immutable
class ScreenTourStep {
  const ScreenTourStep({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

/// Returns calm, practical tour steps tailored to ONLY the screen the user is on.
List<ScreenTourStep> tourStepsForBranch(int branchIndex) {
  switch (branchIndex) {
    case AppRoutes.branchSadhana:
      return const [
        ScreenTourStep(
          icon: Icons.pie_chart_outline_rounded,
          title: 'Balance Wheel',
          description:
              'Spin or tap any slice to inspect Body, Soul, or Studies & Cleanliness. Tap the center to return to the overview.',
        ),
        ScreenTourStep(
          icon: Icons.calendar_today_outlined,
          title: 'Time Filters & Calendar',
          description:
              'Switch between 1W, 1M, 3M, and 6M at the top. Tap any date circle in the calendar to view that day’s full breakdown.',
        ),
        ScreenTourStep(
          icon: Icons.add_circle_outline_rounded,
          title: 'Quick Daily Entry (+)',
          description:
              'Tap the glowing + button in the bottom bar to log today’s Sadhana. Swipe right inside to view past or locked days.',
        ),
        ScreenTourStep(
          icon: Icons.summarize_outlined,
          title: 'In-App Report',
          description:
              'Tap the report icon to open a clean summary of your progress, consistency, and gentle improvement suggestions.',
        ),
      ];
    case AppRoutes.branchSeva:
      return const [
        ScreenTourStep(
          icon: Icons.swipe_outlined,
          title: 'Weekly Roster & Swipe',
          description:
              'Use the arrows to jump weeks, or tap and swipe across Monday–Sunday to see who is serving each day.',
        ),
        ScreenTourStep(
          icon: Icons.volunteer_activism_outlined,
          title: 'My Sevas & Booking',
          description:
              'Devotees can book open slots on active days, view upcoming assignments, or request a replacement if plans change.',
        ),
        ScreenTourStep(
          icon: Icons.history_rounded,
          title: 'Past Weeks Read-Only',
          description:
              'Completed weeks show who served without edit buttons, preserving a clear history of devotional service.',
        ),
      ];
    case AppRoutes.branchLeaderboards:
      return const [
        ScreenTourStep(
          icon: Icons.leaderboard_outlined,
          title: 'Group & Scope Rankings',
          description:
              'View rankings for the selected week and group. Devotees see Top 5 plus their own position to stay encouraged without pressure.',
        ),
        ScreenTourStep(
          icon: Icons.lock_clock_outlined,
          title: 'Locked Weekly Scores',
          description:
              'Weeks run Monday–Sunday and lock permanently Tuesday 12:00 AM IST. All scores are calculated on the server.',
        ),
      ];
    case AppRoutes.branchPreacher:
      return const [
        ScreenTourStep(
          icon: Icons.people_outline_rounded,
          title: 'Monitor Devotees',
          description:
              'Tap any devotee card to open their full profile with their embedded Sadhana analytics and weekly Seva history.',
        ),
        ScreenTourStep(
          icon: Icons.task_alt_rounded,
          title: 'Approvals & Requests',
          description:
              'Approve or reject pending registrations and requests. Every rejection requires a clear, compassionate reason.',
        ),
      ];
    case AppRoutes.branchIm:
      return const [
        ScreenTourStep(
          icon: Icons.assignment_ind_outlined,
          title: 'IM Seva Overview',
          description:
              'Coordinate daily Seva rosters, attendance, and centre assignments from this dedicated dashboard.',
        ),
      ];
    case AppRoutes.branchProfile:
    default:
      return const [
        ScreenTourStep(
          icon: Icons.brightness_6_outlined,
          title: 'Dark & Light Mode',
          description:
              'Tap the sun/moon icon in your Profile card anytime to switch between Kathā Night (dark) and Morning Sky (light).',
        ),
        ScreenTourStep(
          icon: Icons.notifications_outlined,
          title: 'Spiritual Notifications',
          description:
              'Open the bell icon at the top to read daily encouragement and manage your quiet hours or reminder preferences.',
        ),
      ];
  }
}

/// Shows a calm, skippable contextual tour modal for the current screen.
Future<void> showScreenTour({
  required BuildContext context,
  required String screenTitle,
  required List<ScreenTourStep> steps,
}) {
  if (steps.isEmpty) return Future.value();
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _ScreenTourDialog(
      screenTitle: screenTitle,
      steps: steps,
    ),
  );
}

class _ScreenTourDialog extends StatefulWidget {
  const _ScreenTourDialog({
    required this.screenTitle,
    required this.steps,
  });

  final String screenTitle;
  final List<ScreenTourStep> steps;

  @override
  State<_ScreenTourDialog> createState() => _ScreenTourDialogState();
}

class _ScreenTourDialogState extends State<_ScreenTourDialog> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final step = widget.steps[_index];
    final isFirst = _index == 0;
    final isLast = _index == widget.steps.length - 1;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.cardLg),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row: screen tour title + Skip button (never traps user)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.screenTitle} Tour (${_index + 1}/${widget.steps.length})',
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Skip'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Icon halo
            Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primaryContainer,
                ),
                child: Icon(
                  step.icon,
                  size: 30,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            Text(
              step.title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              step.description,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Progress dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.steps.length, (i) {
                final active = i == _index;
                return AnimatedContainer(
                  duration: AppDurations.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    color: active
                        ? colorScheme.primary
                        : colorScheme.outlineVariant,
                  ),
                );
              }),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Back / Next (or Got it)
            Row(
              children: [
                if (!isFirst)
                  TextButton(
                    onPressed: () => setState(() => _index--),
                    child: const Text('Back'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    if (isLast) {
                      Navigator.of(context).pop();
                    } else {
                      setState(() => _index++);
                    }
                  },
                  child: Text(isLast ? 'Got it' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
