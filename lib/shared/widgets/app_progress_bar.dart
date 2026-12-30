import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_theme.dart';

/// Slim rounded progress bar with glowing fill and semantic label.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.progress,
    this.color,
    this.height = 10,
    this.semanticLabel,
  });

  /// Value clamped between `0.0` and `1.0`.
  final double progress;
  final Color? color;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final fillColor = color ?? context.accentColors.green.foreground;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor = isDark
        ? fillColor.withValues(alpha: 0.16)
        : fillColor.withValues(alpha: 0.14);

    return Semantics(
      label: semanticLabel ?? 'Progress ${(clamped * 100).round()} percent',
      value: '${(clamped * 100).round()}%',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppDurations.standard,
              curve: Curves.easeOutCubic,
              widthFactor: clamped,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  boxShadow: clamped > 0 && isDark
                      ? [
                          BoxShadow(
                            color: fillColor.withValues(alpha: 0.45),
                            blurRadius: 10,
                            spreadRadius: 0.5,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
