import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/sadhana_analytics_models.dart';

/// Rotatable haptic 9-slice Balance Wheel inspired by the dark-mode radial
/// Wheel of Balance.
///
/// - Each slice's radial fill reflects its server-calculated `scorePercent`.
/// - Rotating (dragging around the wheel) or tapping a slice triggers a crisp
///   haptic tick and selects that Sadhana category.
/// - Tapping the glowing center score resets selection to Overview (`null`).
class SadhanaBalanceWheel extends StatefulWidget {
  const SadhanaBalanceWheel({
    super.key,
    required this.slices,
    required this.overallPercent,
    required this.selectedSliceId,
    required this.onSelectSlice,
  });

  final List<AnalyticsWheelSlice> slices;
  final double overallPercent;
  final String? selectedSliceId;
  final ValueChanged<String?> onSelectSlice;

  @override
  State<SadhanaBalanceWheel> createState() => _SadhanaBalanceWheelState();
}

class _SadhanaBalanceWheelState extends State<SadhanaBalanceWheel> {
  double _rotationOffsetRad = 0;
  double? _lastAngle;
  int _lastSnappedIndex = -1;

  double _angleFromCenter(Offset localPosition, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    return math.atan2(localPosition.dy - center.dy, localPosition.dx - center.dx);
  }

  double _distanceFromCenter(Offset localPosition, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    return (localPosition - center).distance;
  }

  int _sliceIndexAtAngle(double angle) {
    final count = widget.slices.length;
    if (count == 0) return -1;
    final sweep = (math.pi * 2) / count;
    // Start slice 0 centered at top (-pi/2)
    final normalized = (angle - _rotationOffsetRad + math.pi / 2 + sweep / 2) %
        (math.pi * 2);
    final positive = normalized < 0 ? normalized + math.pi * 2 : normalized;
    return (positive / sweep).floor().clamp(0, count - 1);
  }

  int _indexForTopPointer() {
    return _sliceIndexAtAngle(-math.pi / 2);
  }

  void _handleTapUp(TapUpDetails details, Size size) {
    final dist = _distanceFromCenter(details.localPosition, size);
    final outerRadius = math.min(size.width, size.height) * 0.42;
    final innerRadius = outerRadius * 0.43;

    if (dist <= innerRadius) {
      HapticFeedback.lightImpact();
      widget.onSelectSlice(null);
      return;
    }

    if (dist <= outerRadius + 18) {
      final idx = _sliceIndexAtAngle(_angleFromCenter(details.localPosition, size));
      if (idx >= 0 && idx < widget.slices.length) {
        HapticFeedback.selectionClick();
        final tapped = widget.slices[idx];
        // Toggle back to Overview if tapping already selected slice.
        widget.onSelectSlice(
          widget.selectedSliceId == tapped.id ? null : tapped.id,
        );
      }
    }
  }

  void _handlePanStart(DragStartDetails details, Size size) {
    _lastAngle = _angleFromCenter(details.localPosition, size);
    _lastSnappedIndex = _indexForTopPointer();
  }

  void _handlePanUpdate(DragUpdateDetails details, Size size) {
    final dist = _distanceFromCenter(details.localPosition, size);
    final outerRadius = math.min(size.width, size.height) * 0.44;
    if (dist < outerRadius * 0.35) return;

    final currentAngle = _angleFromCenter(details.localPosition, size);
    if (_lastAngle != null) {
      var delta = currentAngle - _lastAngle!;
      if (delta > math.pi) delta -= math.pi * 2;
      if (delta < -math.pi) delta += math.pi * 2;
      setState(() {
        _rotationOffsetRad += delta;
      });
      final snapped = _indexForTopPointer();
      if (snapped != _lastSnappedIndex && snapped >= 0 && snapped < widget.slices.length) {
        _lastSnappedIndex = snapped;
        HapticFeedback.selectionClick();
        widget.onSelectSlice(widget.slices[snapped].id);
      }
    }
    _lastAngle = currentAngle;
  }

  void _handlePanEnd(DragEndDetails details) {
    _lastAngle = null;
  }

  Color _colorForPillar(BuildContext context, AnalyticsSlicePillar pillar) {
    final accents = context.accentColors;
    return switch (pillar) {
      AnalyticsSlicePillar.body => accents.green.foreground,
      AnalyticsSlicePillar.soul => accents.purple.foreground,
      AnalyticsSlicePillar.studies => accents.blue.foreground,
      AnalyticsSlicePillar.meta => accents.yellow.foreground,
    };
  }

  IconData _iconForSlice(String id) {
    return switch (id) {
      'wake_up' => Icons.wb_sunny_outlined,
      'sleep_rest' => Icons.bedtime_outlined,
      'japa' => Icons.self_improvement_rounded,
      'reading' => Icons.menu_book_outlined,
      'hearing' => Icons.headphones_outlined,
      'morning_program' => Icons.temple_hindu_outlined,
      'study_skills' => Icons.school_outlined,
      'cleanliness' => Icons.cleaning_services_outlined,
      'card_filling' => Icons.fact_check_outlined,
      _ => Icons.donut_large_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final selectedSlice = widget.slices.where((s) => s.id == widget.selectedSliceId).firstOrNull;
    final centerColor = selectedSlice != null
        ? _colorForPillar(context, selectedSlice.pillar)
        : accents.blue.foreground;

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final side = math.min(constraints.maxWidth, 340.0).clamp(240.0, 340.0);
            final size = Size(side, side);
            return Center(
              child: SizedBox(
                width: side,
                height: side,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _handleTapUp(d, size),
                  onPanStart: (d) => _handlePanStart(d, size),
                  onPanUpdate: (d) => _handlePanUpdate(d, size),
                  onPanEnd: _handlePanEnd,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: size,
                        painter: _BalanceWheelPainter(
                          slices: widget.slices,
                          selectedSliceId: widget.selectedSliceId,
                          rotationOffsetRad: _rotationOffsetRad,
                          baseTrackColor: colorScheme.surfaceContainerHighest,
                          dividerColor: colorScheme.surface,
                          labelColor: colorScheme.onSurfaceVariant,
                          activeLabelColor: colorScheme.onSurface,
                          colorForPillar: (p) => _colorForPillar(context, p),
                        ),
                      ),
                      // Center glowing score button
                      Container(
                        width: side * 0.34,
                        height: side * 0.34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.surfaceContainerLowest,
                          border: Border.all(
                            color: centerColor.withValues(alpha: 0.55),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: centerColor.withValues(alpha: 0.22),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  selectedSlice != null
                                      ? '${selectedSlice.scorePercent.round()}%'
                                      : '${widget.overallPercent.round()}%',
                                  style: textTheme.headlineMedium?.copyWith(
                                    color: colorScheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (selectedSlice != null)
                                      Icon(
                                        _iconForSlice(selectedSlice.id),
                                        size: 12,
                                        color: centerColor,
                                      ),
                                    if (selectedSlice != null)
                                      const SizedBox(width: 3),
                                    Text(
                                      selectedSlice != null
                                          ? selectedSlice.shortLabel
                                          : 'Overall',
                                      maxLines: 1,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: selectedSlice != null
                                            ? centerColor
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                                if (selectedSlice != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      'Tap for all',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontSize: 9,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Top pointer indicator
                      Positioned(
                        top: 2,
                        child: Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 20,
                          color: colorScheme.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xxs,
          children: [
            _PillarLegendDot(
              label: 'Body',
              color: accents.green.foreground,
            ),
            _PillarLegendDot(
              label: 'Soul',
              color: accents.purple.foreground,
            ),
            _PillarLegendDot(
              label: 'Studies & Clean',
              color: accents.blue.foreground,
            ),
            _PillarLegendDot(
              label: 'Card',
              color: accents.yellow.foreground,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'Rotate or tap a slice to inspect • Tap center for Overview',
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PillarLegendDot extends StatelessWidget {
  const _PillarLegendDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _BalanceWheelPainter extends CustomPainter {
  _BalanceWheelPainter({
    required this.slices,
    required this.selectedSliceId,
    required this.rotationOffsetRad,
    required this.baseTrackColor,
    required this.dividerColor,
    required this.labelColor,
    required this.activeLabelColor,
    required this.colorForPillar,
  });

  final List<AnalyticsWheelSlice> slices;
  final String? selectedSliceId;
  final double rotationOffsetRad;
  final Color baseTrackColor;
  final Color dividerColor;
  final Color labelColor;
  final Color activeLabelColor;
  final Color Function(AnalyticsSlicePillar) colorForPillar;

  @override
  void paint(Canvas canvas, Size size) {
    if (slices.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final maxOuterRadius = math.min(size.width, size.height) * 0.40;
    final innerRadius = maxOuterRadius * 0.46;
    final sweep = (math.pi * 2) / slices.length;
    const gapRad = 0.045;

    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final isSelected = slice.id == selectedSliceId;
      final startAngle = -math.pi / 2 + rotationOffsetRad + i * sweep - sweep / 2 + gapRad / 2;
      final usableSweep = sweep - gapRad;
      final sliceOuter = isSelected ? maxOuterRadius + 9 : maxOuterRadius;
      final fillRatio = (slice.scorePercent / 100.0).clamp(0.12, 1.0);
      final filledRadius = innerRadius + (sliceOuter - innerRadius) * fillRatio;
      final color = colorForPillar(slice.pillar);

      // Background track wedge
      final trackPath = _annularWedge(
        center: center,
        innerR: innerRadius,
        outerR: sliceOuter,
        startAngle: startAngle,
        sweepAngle: usableSweep,
      );
      canvas.drawPath(
        trackPath,
        Paint()
          ..color = isSelected
              ? color.withValues(alpha: 0.16)
              : baseTrackColor.withValues(alpha: 0.65)
          ..style = PaintingStyle.fill,
      );

      // Value-filled radial wedge
      final fillPath = _annularWedge(
        center: center,
        innerR: innerRadius,
        outerR: filledRadius,
        startAngle: startAngle,
        sweepAngle: usableSweep,
      );
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = RadialGradient(
            center: Alignment.center,
            radius: 0.55,
            colors: [
              color.withValues(alpha: isSelected ? 0.55 : 0.34),
              color.withValues(alpha: isSelected ? 0.96 : 0.78),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: sliceOuter))
          ..style = PaintingStyle.fill,
      );

      // Crisp highlight rim for active slice
      if (isSelected) {
        canvas.drawPath(
          trackPath,
          Paint()
            ..color = color.withValues(alpha: 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }

      // Outer short label
      final midAngle = startAngle + usableSweep / 2;
      final labelRadius = maxOuterRadius + 20;
      final labelOffset = Offset(
        center.dx + math.cos(midAngle) * labelRadius,
        center.dy + math.sin(midAngle) * labelRadius,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: slice.shortLabel,
          style: TextStyle(
            fontSize: isSelected ? 11.5 : 10,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? activeLabelColor : labelColor,
            fontFamily: 'PlusJakartaSans',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(labelOffset.dx - tp.width / 2, labelOffset.dy - tp.height / 2));

      // Subtle percentage inside outer track
      final pctRadius = innerRadius + (sliceOuter - innerRadius) * 0.62;
      final pctOffset = Offset(
        center.dx + math.cos(midAngle) * pctRadius,
        center.dy + math.sin(midAngle) * pctRadius,
      );
      final pctPainter = TextPainter(
        text: TextSpan(
          text: '${slice.scorePercent.round()}',
          style: TextStyle(
            fontSize: isSelected ? 11 : 9.5,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: isSelected ? 1.0 : 0.85),
            fontFamily: 'PlusJakartaSans',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      pctPainter.paint(
        canvas,
        Offset(pctOffset.dx - pctPainter.width / 2, pctOffset.dy - pctPainter.height / 2),
      );
    }

    // Subtle decorative confetti dots inside the center halo (inspired by photo #1)
    final rng = math.Random(42);
    for (var d = 0; d < 28; d++) {
      final a = rng.nextDouble() * math.pi * 2;
      final r = innerRadius * (0.58 + rng.nextDouble() * 0.36);
      final dotColor = colorForPillar(
        AnalyticsSlicePillar.values[d % AnalyticsSlicePillar.values.length],
      ).withValues(alpha: 0.45);
      canvas.drawCircle(
        Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r),
        1.2 + rng.nextDouble() * 1.4,
        Paint()..color = dotColor,
      );
    }
  }

  Path _annularWedge({
    required Offset center,
    required double innerR,
    required double outerR,
    required double startAngle,
    required double sweepAngle,
  }) {
    final path = Path()
      ..arcTo(
        Rect.fromCircle(center: center, radius: outerR),
        startAngle,
        sweepAngle,
        false,
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: innerR),
        startAngle + sweepAngle,
        -sweepAngle,
        false,
      )
      ..close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _BalanceWheelPainter oldDelegate) {
    return oldDelegate.selectedSliceId != selectedSliceId ||
        oldDelegate.rotationOffsetRad != rotationOffsetRad ||
        oldDelegate.slices != slices;
  }
}
