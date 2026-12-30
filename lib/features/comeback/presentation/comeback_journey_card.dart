import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/comeback_models.dart';

/// Compact progress banner shown while a devotee is in a 7-day comeback journey.
///
/// Separate from scoring, streaks, and leaderboards. Shows no failure states
/// or penalty counts if a day is missed.
class ComebackJourneyCard extends StatelessWidget {
  const ComebackJourneyCard({
    super.key,
    required this.data,
  });

  final ComebackStatusData data;

  @override
  Widget build(BuildContext context) {
    if (!data.isInProgress) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final progress = (data.journeyDay / 7).clamp(0.0, 1.0);

    return AppBentoCard(
      radius: AppRadius.cardLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wb_sunny_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Day ${data.journeyDay} of 7',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const AppStatusChip(
                label: 'Renewed journey',
                tone: AppStatusTone.info,
              ),
            ],
          ),
          if (data.journeyMessage != null && data.journeyMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              data.journeyMessage!,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
            ),
          ),
          if (data.completedMilestones.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: data.completedMilestones.map((key) {
                final label = kComebackMilestoneLabels[key] ?? key;
                return AppStatusChip(
                  label: label,
                  tone: AppStatusTone.success,
                  icon: Icons.verified_outlined,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
