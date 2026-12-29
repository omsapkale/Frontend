import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Shows a joyful, ecstatic "Hari Bol!" celebration overlay when a devotee
/// submits a new daily Sadhana card.
///
/// Uses the bundled devotee artwork (`assets/images/hari_bol_devotee.jpg`) with
/// bouncy jump/squash-and-stretch animation and golden/colorful sparkles.
/// Note: Dropping an original animated `hari_bol_devotee.gif` into
/// `assets/images/` works identically via `Image.asset`.
Future<void> showHariBolCelebration(
  BuildContext context, {
  required double cardFillingMarks,
  required bool isLate,
  required double calculatedScore,
}) {
  HapticFeedback.mediumImpact();
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (_) => _HariBolDialog(
      cardFillingMarks: cardFillingMarks,
      isLate: isLate,
      calculatedScore: calculatedScore,
    ),
  );
}

class _HariBolDialog extends StatefulWidget {
  const _HariBolDialog({
    required this.cardFillingMarks,
    required this.isLate,
    required this.calculatedScore,
  });

  final double cardFillingMarks;
  final bool isLate;
  final double calculatedScore;

  @override
  State<_HariBolDialog> createState() => _HariBolDialogState();
}

class _HariBolDialogState extends State<_HariBolDialog>
    with TickerProviderStateMixin {
  late final AnimationController _jumpController;
  late final AnimationController _confettiController;

  @override
  void initState() {
    super.initState();
    _jumpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    )..repeat(reverse: true);
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final accents = context.accentColors;
    final colorScheme = context.colorScheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: AppBentoCard(
        radius: AppRadius.cardLg,
        padding: const EdgeInsets.all(AppSpacing.lg),
        accent: accents.yellow,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Animated celebratory confetti sparkles behind & around character
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confettiController,
                  builder: (_, _) => CustomPaint(
                    painter: _SparkleConfettiPainter(
                      progress: _confettiController.value,
                      colors: [
                        accents.yellow.foreground,
                        accents.green.foreground,
                        accents.blue.foreground,
                        accents.purple.foreground,
                        accents.orange.foreground,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'HARI BOL! 🙌',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: accents.yellow.foreground,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  widget.isLate
                      ? 'Sadhana Card Saved — Consistency Kept!'
                      : 'Sadhana Card Completed!',
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                // Bouncy jumping devotee image
                AnimatedBuilder(
                  animation: _jumpController,
                  builder: (context, child) {
                    final t = Curves.easeInOut.transform(_jumpController.value);
                    final dy = -22.0 * t;
                    final scaleX = 1.0 - 0.04 * (1 - t);
                    final scaleY = 1.0 + 0.05 * t;
                    return Transform.translate(
                      offset: Offset(0, dy),
                      child: Transform.scale(
                        scaleX: scaleX,
                        scaleY: scaleY,
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    width: 170,
                    height: 210,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(
                        color: accents.yellow.foreground.withValues(alpha: 0.7),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accents.yellow.foreground.withValues(alpha: 0.28),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card - 2),
                      child: Image.asset(
                        'assets/images/hari_bol_devotee.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppStatusChip(
                      label: widget.isLate
                          ? '0 card marks (Late)'
                          : '+${widget.cardFillingMarks.toStringAsFixed(0)} card marks',
                      tone: widget.isLate
                          ? AppStatusTone.warning
                          : AppStatusTone.success,
                      icon: widget.isLate
                          ? Icons.schedule_outlined
                          : Icons.verified_outlined,
                    ),
                    AppStatusChip(
                      label: 'Score: ${widget.calculatedScore.toStringAsFixed(0)}',
                      tone: AppStatusTone.info,
                      icon: Icons.insights_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Done',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SparkleConfettiPainter extends CustomPainter {
  _SparkleConfettiPainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(108);
    for (var i = 0; i < 24; i++) {
      final baseX = rng.nextDouble() * size.width;
      final baseY = rng.nextDouble() * size.height;
      final speed = 0.4 + rng.nextDouble() * 0.8;
      final phase = (progress * speed + rng.nextDouble()) % 1.0;
      final y = (baseY + phase * 42) % size.height;
      final x = baseX + math.sin(phase * math.pi * 2) * 8;
      final radius = 2.0 + rng.nextDouble() * 2.5;
      final alpha = (math.sin(phase * math.pi)).clamp(0.15, 0.85);
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = colors[i % colors.length].withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
