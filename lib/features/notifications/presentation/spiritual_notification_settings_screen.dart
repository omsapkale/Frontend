import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/spiritual_notification_engine.dart';
import '../domain/spiritual_notification_models.dart';

/// User controls for the Spiritual Encouragement Notification Engine:
/// - Master enable/disable switch
/// - Adaptive quiet hours (learns from individual sleep/wake pattern) or manual
/// - Daily frequency cap (`1`, `2`, `3`)
/// - Individual toggles for all 7 emotional categories + live Preview buttons
class SpiritualNotificationSettingsScreen extends ConsumerWidget {
  const SpiritualNotificationSettingsScreen({super.key});

  Future<void> _pickTime(
    BuildContext context, {
    required int hour,
    required int minute,
    required void Function(int h, int m) onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
    );
    if (picked != null) {
      onPicked(picked.hour, picked.minute);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(spiritualNotificationsControllerProvider);
    final controller =
        ref.read(spiritualNotificationsControllerProvider.notifier);
    final prefs = state.preferences;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Spiritual Notifications'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableFormMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Master switch
              AppBentoCard(
                radius: AppRadius.cardLg,
                accent: prefs.enabled ? accents.purple : null,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Spiritual Encouragement',
                    style: textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    'Receive gentle, scripture-based encouragement tailored to your Sadhana rhythm. Never guilt-based.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  value: prefs.enabled,
                  onChanged: controller.toggleMaster,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Timing & Quiet Hours
              AppBentoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Timing & Quiet Hours', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Adapt to my Sadhana schedule'),
                      subtitle: Text(
                        'Automatically respects your usual bedtime and wake-up time.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      value: prefs.autoAdaptFromActivity,
                      onChanged: prefs.enabled
                          ? (v) => controller.updatePreferences(
                                prefs.copyWith(autoAdaptFromActivity: v),
                              )
                          : null,
                    ),
                    const Divider(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Quiet hours', style: textTheme.bodyMedium),
                        Text(
                          prefs.quietHoursLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: accents.blue.foreground,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: AppSecondaryButton(
                            label: 'Start',
                            icon: Icons.bedtime_outlined,
                            onPressed: (!prefs.enabled ||
                                    prefs.autoAdaptFromActivity)
                                ? null
                                : () => _pickTime(
                                      context,
                                      hour: prefs.quietHoursStartHour,
                                      minute: prefs.quietHoursStartMinute,
                                      onPicked: (h, m) =>
                                          controller.updatePreferences(
                                        prefs.copyWith(
                                          quietHoursStartHour: h,
                                          quietHoursStartMinute: m,
                                        ),
                                      ),
                                    ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppSecondaryButton(
                            label: 'End',
                            icon: Icons.wb_sunny_outlined,
                            onPressed: (!prefs.enabled ||
                                    prefs.autoAdaptFromActivity)
                                ? null
                                : () => _pickTime(
                                      context,
                                      hour: prefs.quietHoursEndHour,
                                      minute: prefs.quietHoursEndMinute,
                                      onPicked: (h, m) =>
                                          controller.updatePreferences(
                                        prefs.copyWith(
                                          quietHoursEndHour: h,
                                          quietHoursEndMinute: m,
                                        ),
                                      ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Maximum per day', style: textTheme.bodyMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      children: [1, 2, 3].map((limit) {
                        return ChoiceChip(
                          label: Text('$limit / day'),
                          selected: prefs.dailyLimit == limit,
                          onSelected: prefs.enabled
                              ? (_) => controller.updatePreferences(
                                    prefs.copyWith(dailyLimit: limit),
                                  )
                              : null,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 7 Category Toggles
              Text('Encouragement Categories', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Disabling a category prevents any message in that category from being sent.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ...SpiritualCategory.values.map((cat) {
                final enabled = prefs.enabledCategories.contains(cat);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: AppBentoCard(
                    radius: AppRadius.cardSm,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(cat.label, style: textTheme.titleSmall),
                          subtitle: Text(
                            cat.description,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          value: prefs.enabled && enabled,
                          onChanged: prefs.enabled
                              ? (v) => controller.toggleCategory(cat, v)
                              : null,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            AppStatusChip(
                              label: cat.primaryReference,
                              tone: AppStatusTone.neutral,
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.visibility_outlined, size: 16),
                              label: const Text('Preview'),
                              onPressed: () {
                                final rec = controller.previewForCategory(cat);
                                if (rec != null && context.mounted) {
                                  context.push(
                                    '/notifications/spiritual/${rec.id}',
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
