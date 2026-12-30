import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/spiritual_artwork.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/comeback_repository.dart';
import '../domain/comeback_models.dart';

/// Peaceful, non-shaming Welcome Back screen shown once per return.
///
/// Uses zero red/warning indicators, preserves all historical stats, creates
/// no backlog tasks, and keeps server scoring/validation rules unchanged.
class WelcomeBackScreen extends ConsumerStatefulWidget {
  const WelcomeBackScreen({super.key});

  @override
  ConsumerState<WelcomeBackScreen> createState() => _WelcomeBackScreenState();
}

class _WelcomeBackScreenState extends ConsumerState<WelcomeBackScreen> {
  ComebackStartMode _startMode = ComebackStartMode.completeSadhana;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(comebackStatusControllerProvider.notifier).markShown();
    });
  }

  Future<void> _dismiss() async {
    await ref.read(comebackStatusControllerProvider.notifier).markDismissed();
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.sadhanaPath);
    }
  }

  Future<void> _startToday() async {
    await ref
        .read(comebackStatusControllerProvider.notifier)
        .markStarted(_startMode);
    if (!mounted) return;
    context.go(AppRoutes.sadhanaLogPath);
  }

  void _viewPreviousProgress() {
    ref.read(comebackStatusControllerProvider.notifier).markDismissed();
    context.go(AppRoutes.sadhanaPath);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final statusAsync = ref.watch(comebackStatusControllerProvider);
    final data = statusAsync.asData?.value;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Dismiss',
            icon: const Icon(Icons.close),
            onPressed: _dismiss,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Subtle devotional hero backdrop (swap photo via SpiritualArtworkSlot.welcomeBack)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.cardLg),
                child: SpiritualHeroBackdrop(
                  slot: SpiritualArtworkSlot.welcomeBack,
                  height: 120,
                  child: Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorScheme.surface.withValues(alpha: 0.72),
                      ),
                      child: Icon(
                        Icons.self_improvement_rounded,
                        size: 38,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              Text(
                'Welcome back 🙏',
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              AppBentoCard(
                radius: AppRadius.cardLg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "It's okay. Your journey doesn't end because of a few missed days.",
                      style: textTheme.bodyLarge?.copyWith(height: 1.45),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      "You don't have to fix everything today. Your previous efforts still matter.",
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      "Just take the next sincere step. Begin again with today's Sadhana.",
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              // Previous achievements only (never rank drops or current low score)
              if (data != null &&
                  (data.previousWeeklyPercent != null ||
                      data.totalPracticeDays > 0)) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.center,
                  children: [
                    if (data.previousWeeklyPercent != null)
                      AppStatusChip(
                        label:
                            'Previous weekly achievement: ${data.previousWeeklyPercent!.toStringAsFixed(0)}%',
                        tone: AppStatusTone.info,
                        icon: Icons.history_rounded,
                      ),
                    if (data.totalPracticeDays > 0)
                      AppStatusChip(
                        label: '${data.totalPracticeDays} practice days recorded',
                        tone: AppStatusTone.neutral,
                        icon: Icons.spa_outlined,
                      ),
                  ],
                ),
              ],

              const SizedBox(height: AppSpacing.lg),

              // Optional, never required starting focus (UI guidance only)
              Text(
                'How would you like to begin again? (optional)',
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<ComebackStartMode>(
                segments: const [
                  ButtonSegment(
                    value: ComebackStartMode.completeSadhana,
                    label: Text('Complete Sadhana'),
                  ),
                  ButtonSegment(
                    value: ComebackStartMode.oneActivity,
                    label: Text('One Activity'),
                  ),
                ],
                selected: {_startMode},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) {
                    setState(() => _startMode = sel.first);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.xl),

              // Primary & Secondary CTAs
              FilledButton.icon(
                onPressed: _startToday,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text("Start Today's Sadhana"),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _viewPreviousProgress,
                icon: const Icon(Icons.insights_outlined),
                label: const Text('View My Previous Progress'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),

              const SizedBox(height: AppSpacing.lg),
              // Scripture reference citations only (no generated translations)
              if (data != null && data.scriptureRefs.isNotEmpty)
                Text(
                  'Further reading: ${data.scriptureRefs.join(' · ')}',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
