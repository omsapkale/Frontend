import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/spiritual_notification_engine.dart';
import '../domain/spiritual_notification_models.dart';

/// Displays a full spiritual encouragement message, keeping the **original
/// scripture reference** strictly separated from the paraphrased notification
/// body, with an optional deep-linked devotional action.
class SpiritualNotificationDetailScreen extends ConsumerStatefulWidget {
  const SpiritualNotificationDetailScreen({
    super.key,
    required this.recordId,
  });

  final String recordId;

  @override
  ConsumerState<SpiritualNotificationDetailScreen> createState() =>
      _SpiritualNotificationDetailScreenState();
}

class _SpiritualNotificationDetailScreenState
    extends ConsumerState<SpiritualNotificationDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref
          .read(spiritualNotificationsControllerProvider.notifier)
          .markOpened(widget.recordId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(spiritualNotificationsControllerProvider);
    final record = state.recordById(widget.recordId);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;

    if (record == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Encouragement')),
        body: const Center(
          child: AppEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'Message not found',
            message: 'This encouragement message may have been cleared.',
          ),
        ),
      );
    }

    final tpl = record.template;
    final scrip = record.scripture;

    return Scaffold(
      appBar: AppBar(
        title: Text(tpl.category.shortLabel),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableFormMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Paraphrased devotional encouragement (clearly NOT a quote)
              AppBentoCard(
                radius: AppRadius.cardLg,
                accent: accents.purple,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        AppBadge(
                          label: tpl.category.shortLabel,
                          accent: accents.purple,
                        ),
                        AppStatusChip(
                          label: tpl.tone.label,
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      tpl.title,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      tpl.body,
                      style: textTheme.bodyLarge?.copyWith(
                        height: 1.45,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Inspired by ${scrip.shortRef} (devotional reflection, not a direct quote).',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 2. Separate Scripture Reference Card
              AppBentoCard(
                radius: AppRadius.cardLg,
                accent: accents.yellow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scrip.bookName,
                                style: textTheme.labelMedium?.copyWith(
                                  color: accents.yellow.foreground,
                                ),
                              ),
                              Text(
                                scrip.shortRef,
                                style: textTheme.titleLarge,
                              ),
                            ],
                          ),
                        ),
                        AppStatusChip(
                          label: scrip.verificationStatus.label,
                          tone: scrip.verificationStatus ==
                                  ScriptureVerificationStatus.verified
                              ? AppStatusTone.success
                              : AppStatusTone.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (scrip.originalText != null &&
                        scrip.originalText!.isNotEmpty) ...[
                      Text(
                        scrip.originalText!,
                        style: textTheme.bodyMedium?.copyWith(
                          fontFamily: 'NotoSansDevanagari',
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    if (scrip.transliteration != null &&
                        scrip.transliteration!.isNotEmpty) ...[
                      Text(
                        scrip.transliteration!,
                        style: textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    Text(
                      scrip.scriptureTranslationNote,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Source: ${scrip.sourceUrl}',
                      style: textTheme.labelSmall?.copyWith(
                        color: accents.blue.foreground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 3. Short spiritual explanation
              AppBentoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reflection', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      tpl.spiritualExplanation,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // 4. Suggested action (optional — user can read peacefully without acting)
              AppPrimaryButton(
                label: tpl.suggestedActionLabel,
                icon: Icons.arrow_forward_rounded,
                onPressed: () {
                  ref
                      .read(spiritualNotificationsControllerProvider.notifier)
                      .markActionTaken(record.id);
                  context.push(tpl.suggestedActionRoute);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              AppSecondaryButton(
                label: 'Just read & return',
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
