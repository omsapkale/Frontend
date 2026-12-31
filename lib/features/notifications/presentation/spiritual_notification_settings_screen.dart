import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
import '../../profile/presentation/profile_controller.dart';
import '../data/spiritual_notification_engine.dart';
import '../domain/spiritual_notification_models.dart';

/// Clean, uncluttered controls for the Spiritual Encouragement Engine.
///
/// Most devotees only ever need the master toggle and quiet hours. Individual
/// topic controls sit tucked inside an optional **Advanced** section.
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

    final profileState = ref.watch(profileControllerProvider);
    final profile = profileState.profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableFormMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Daily 9 PM IST Sadhana Reminder (moved from Profile → Preferences)
              if (profile != null) ...[
                AppBentoCard(
                  radius: AppRadius.cardLg,
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Daily 9 PM IST Sadhana Reminder',
                      style: textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      'Remind me to fill my daily Sadhana card',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    value: profile.dailySadhanaReminderEnabled,
                    onChanged: profileState.isMutating
                        ? null
                        : (val) => ref
                            .read(profileControllerProvider.notifier)
                            .updateNotificationSettings(val),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              // 1. Single primary toggle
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
                    'Gentle, scripture-inspired push notifications based on your Sadhana rhythm. Never guilt-based.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  value: prefs.enabled,
                  onChanged: controller.toggleMaster,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 2. Quiet hours & frequency
              AppBentoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quiet Hours & Frequency', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Adapt to my Sadhana schedule'),
                      subtitle: Text(
                        'Respects your usual bedtime and wake-up time automatically.',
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
                        Flexible(
                          child: Text(
                            'Quiet hours',
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            prefs.quietHoursLabel,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: textTheme.labelLarge?.copyWith(
                              color: accents.blue.foreground,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!prefs.autoAdaptFromActivity) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: AppSecondaryButton(
                              label: 'Start',
                              icon: Icons.bedtime_outlined,
                              onPressed: !prefs.enabled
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
                              onPressed: !prefs.enabled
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
                    ],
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

              // 3. Optional collapsed Advanced section (all 7 ON by default)
              AppBentoCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xxs,
                  ),
                  title: Text('Advanced topics', style: textTheme.titleSmall),
                  subtitle: Text(
                    'All 7 topics are enabled automatically. Expand only if you want to mute or preview one.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  children: SpiritualCategory.values.map((cat) {
                    final enabled = prefs.enabledCategories.contains(cat);
                    return ListTile(
                      title: Text(cat.shortLabel, style: textTheme.bodyMedium),
                      subtitle: Text(
                        cat.primaryReference,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Preview ${cat.shortLabel}',
                            icon: const Icon(Icons.visibility_outlined, size: 20),
                            onPressed: () {
                              final rec = controller.previewForCategory(cat);
                              if (rec != null && context.mounted) {
                                context.push('/notifications/spiritual/${rec.id}');
                              }
                            },
                          ),
                          Switch(
                            value: prefs.enabled && enabled,
                            onChanged: prefs.enabled
                                ? (v) => controller.toggleCategory(cat, v)
                                : null,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
