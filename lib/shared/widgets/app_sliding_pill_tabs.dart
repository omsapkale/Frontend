import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Sleek iOS/Strava-style pill segmented bar with a smoothly sliding thumb.
class AppSlidingPillTabs<T> extends StatelessWidget {
  const AppSlidingPillTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
    this.height = 42,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onSelected;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final selectedIndex = values.indexOf(selected).clamp(0, values.length - 1);
    final count = values.length;

    final trackColor = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainer;
    final thumbColor = isDark
        ? colorScheme.onSurface
        : colorScheme.primary;
    final selectedTextColor = isDark
        ? colorScheme.surfaceContainerLowest
        : colorScheme.onPrimary;
    final unselectedTextColor = colorScheme.onSurfaceVariant;

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          width: 0.7,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / count;
          final alignX = count <= 1
              ? 0.0
              : -1.0 + (2.0 * selectedIndex / (count - 1));

          return Stack(
            children: [
              // Smoothly sliding pill thumb
              AnimatedAlign(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment(alignX, 0),
                child: Container(
                  width: segmentWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: thumbColor,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: thumbColor.withValues(alpha: 0.22),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                ),
              ),
              // Interactive labels
              Row(
                children: [
                  for (final value in values)
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          if (value != selected) {
                            HapticFeedback.selectionClick();
                            onSelected(value);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            style: (theme.textTheme.labelLarge ?? const TextStyle())
                                .copyWith(
                              color: value == selected
                                  ? selectedTextColor
                                  : unselectedTextColor,
                              fontWeight: value == selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            child: Text(
                              labelBuilder(value),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
