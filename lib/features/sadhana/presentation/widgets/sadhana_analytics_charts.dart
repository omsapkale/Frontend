import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/sadhana_analytics_models.dart';

/// 3-Pillar Radar (Triangle Spider) Chart showing Body %, Soul %, and
/// Studies & Cleanliness % against the 100% target.
class PillarRadarChart extends StatelessWidget {
  const PillarRadarChart({
    super.key,
    required this.bodyPercent,
    required this.soulPercent,
    required this.studiesPercent,
  });

  final double bodyPercent;
  final double soulPercent;
  final double studiesPercent;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final colorScheme = context.colorScheme;
    return SizedBox(
      height: 205,
      child: CustomPaint(
        size: Size.infinite,
        painter: _RadarPainter(
          values: [bodyPercent, soulPercent, studiesPercent],
          labels: [
            'Body\n${bodyPercent.round()}%',
            'Soul\n${soulPercent.round()}%',
            'Studies\n${studiesPercent.round()}%',
          ],
          accentColor: accents.purple.foreground,
          gridColor: colorScheme.outlineVariant,
          labelColor: colorScheme.onSurface,
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.values,
    required this.labels,
    required this.accentColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<double> values;
  final List<String> labels;
  final Color accentColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 12);
    final radius = math.min(size.width, size.height) * 0.34;
    final angles = List.generate(3, (i) => -math.pi / 2 + i * (math.pi * 2 / 3));

    // Concentric guide rings (33%, 66%, 100%)
    for (final factor in [0.33, 0.66, 1.0]) {
      final ring = Path();
      for (var i = 0; i < 3; i++) {
        final pt = Offset(
          center.dx + math.cos(angles[i]) * radius * factor,
          center.dy + math.sin(angles[i]) * radius * factor,
        );
        if (i == 0) {
          ring.moveTo(pt.dx, pt.dy);
        } else {
          ring.lineTo(pt.dx, pt.dy);
        }
      }
      ring.close();
      canvas.drawPath(
        ring,
        Paint()
          ..color = gridColor.withValues(alpha: factor == 1.0 ? 0.9 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    // Spokes & Labels
    for (var i = 0; i < 3; i++) {
      final outer = Offset(
        center.dx + math.cos(angles[i]) * radius,
        center.dy + math.sin(angles[i]) * radius,
      );
      canvas.drawLine(
        center,
        outer,
        Paint()
          ..color = gridColor.withValues(alpha: 0.4)
          ..strokeWidth = 1,
      );

      final labelPos = Offset(
        center.dx + math.cos(angles[i]) * (radius + 28),
        center.dy + math.sin(angles[i]) * (radius + 24),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: labelColor,
            fontFamily: 'PlusJakartaSans',
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(labelPos.dx - tp.width / 2, labelPos.dy - tp.height / 2));
    }

    // Value polygon
    final dataPath = Path();
    for (var i = 0; i < 3; i++) {
      final ratio = (values[i] / 100.0).clamp(0.05, 1.0);
      final pt = Offset(
        center.dx + math.cos(angles[i]) * radius * ratio,
        center.dy + math.sin(angles[i]) * radius * ratio,
      );
      if (i == 0) {
        dataPath.moveTo(pt.dx, pt.dy);
      } else {
        dataPath.lineTo(pt.dx, pt.dy);
      }
    }
    dataPath.close();

    canvas.drawPath(
      dataPath,
      Paint()
        ..color = accentColor.withValues(alpha: 0.25)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      dataPath,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Vertex dots
    for (var i = 0; i < 3; i++) {
      final ratio = (values[i] / 100.0).clamp(0.05, 1.0);
      final pt = Offset(
        center.dx + math.cos(angles[i]) * radius * ratio,
        center.dy + math.sin(angles[i]) * radius * ratio,
      );
      canvas.drawCircle(pt, 4, Paint()..color = accentColor);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.values != values;
  }
}

/// Equal 1/3 Weight Contribution Donut Chart: `(Body% + Soul% + Studies%) / 3`.
class PillarContributionDonut extends StatelessWidget {
  const PillarContributionDonut({
    super.key,
    required this.bodyPercent,
    required this.soulPercent,
    required this.studiesPercent,
  });

  final double bodyPercent;
  final double soulPercent;
  final double studiesPercent;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final textTheme = context.textTheme;
    final finalPct = (bodyPercent + soulPercent + studiesPercent) / 3.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = constraints.maxWidth < 290;
        final donut = SizedBox(
          width: 118,
          height: 118,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(118, 118),
                painter: _EqualDonutPainter(
                  colors: [
                    accents.green.foreground,
                    accents.purple.foreground,
                    accents.blue.foreground,
                  ],
                  fills: [
                    bodyPercent / 100.0,
                    soulPercent / 100.0,
                    studiesPercent / 100.0,
                  ],
                  trackColor: context.colorScheme.surfaceContainerHighest,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${finalPct.toStringAsFixed(1)}%',
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text('Final', style: textTheme.labelSmall),
                  ],
                ),
              ),
            ],
          ),
        );
        final legend = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ContributionRow(
              label: 'Body (⅓ weight)',
              value: '${bodyPercent.toStringAsFixed(1)}%',
              color: accents.green.foreground,
            ),
            const SizedBox(height: AppSpacing.xs),
            _ContributionRow(
              label: 'Soul (⅓ weight)',
              value: '${soulPercent.toStringAsFixed(1)}%',
              color: accents.purple.foreground,
            ),
            const SizedBox(height: AppSpacing.xs),
            _ContributionRow(
              label: 'Studies (⅓ weight)',
              value: '${studiesPercent.toStringAsFixed(1)}%',
              color: accents.blue.foreground,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Each pillar contributes equally regardless of raw max marks.',
              style: textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: donut),
              const SizedBox(height: AppSpacing.sm),
              legend,
            ],
          );
        }
        return Row(
          children: [
            donut,
            const SizedBox(width: AppSpacing.md),
            Expanded(child: legend),
          ],
        );
      },
    );
  }
}

class _ContributionRow extends StatelessWidget {
  const _ContributionRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: context.textTheme.bodySmall)),
        Text(
          value,
          style: context.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _EqualDonutPainter extends CustomPainter {
  _EqualDonutPainter({
    required this.colors,
    required this.fills,
    required this.trackColor,
  });

  final List<Color> colors;
  final List<double> fills;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    const thirdSweep = (math.pi * 2) / 3;
    const gap = 0.12;

    for (var i = 0; i < 3; i++) {
      final start = -math.pi / 2 + i * thirdSweep + gap / 2;
      const usable = thirdSweep - gap;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        usable,
        false,
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        usable * fills[i].clamp(0.05, 1.0),
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EqualDonutPainter oldDelegate) =>
      oldDelegate.fills != fills;
}

/// Weekly Locked-Week Bar Chart (current incomplete week clearly styled).
class WeeklyScoreBarChart extends StatelessWidget {
  const WeeklyScoreBarChart({super.key, required this.weeks});

  final List<WeeklyScorePoint> weeks;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final useScroll = weeks.length > 6;

    Widget buildColumn(WeeklyScorePoint w) {
      final isNow = !w.locked;
      final heightFactor = (w.finalPercent / 100.0).clamp(0.08, 1.0);
      final topGrad = isNow ? const Color(0xFFF2B84B) : const Color(0xFF8ACBFF);
      final botGrad = isNow ? const Color(0xFFFFE7A8) : const Color(0xFFE0F2FF);
      final labelColor = isNow
          ? accents.yellow.foreground
          : colorScheme.onSurfaceVariant;

      final col = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              '${w.finalPercent.round()}',
              maxLines: 1,
              softWrap: false,
              style: textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: isNow ? FontWeight.w700 : FontWeight.w500,
                color: isNow
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: 14,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: heightFactor,
                      child: Container(
                        width: 14,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [topGrad, botGrad],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Divider(
              height: 1,
              thickness: 0.6,
              color: colorScheme.outlineVariant,
            ),
            const SizedBox(height: 6),
            Text(
              isNow ? 'Now' : w.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: isNow ? FontWeight.w700 : FontWeight.w500,
                color: labelColor,
              ),
            ),
          ],
        ),
      );

      if (useScroll) {
        return SizedBox(width: 40, child: col);
      }
      return Expanded(child: col);
    }

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: weeks.map(buildColumn).toList(),
    );

    return SizedBox(
      height: 168,
      child: useScroll
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: row,
            )
          : row,
    );
  }
}

/// 3-Pillar Multi-Line Trend Chart (Body, Soul, Studies & Cleanliness).
class PillarTrendLineChart extends StatelessWidget {
  const PillarTrendLineChart({super.key, required this.weeks});

  final List<WeeklyScorePoint> weeks;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final colorScheme = context.colorScheme;
    if (weeks.length < 2) {
      return Text('Not enough weeks for a trend line yet.', style: context.textTheme.bodySmall);
    }

    return Column(
      children: [
        SizedBox(
          height: 150,
          width: double.infinity,
          child: CustomPaint(
            painter: _MultiLinePainter(
              series: [
                weeks.map((w) => w.bodyPercent).toList(),
                weeks.map((w) => w.soulPercent).toList(),
                weeks.map((w) => w.studiesPercent).toList(),
              ],
              colors: [
                accents.green.foreground,
                accents.purple.foreground,
                accents.blue.foreground,
              ],
              gridColor: colorScheme.outlineVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xxs,
          children: [
            _ChartDotLabel(color: accents.green.foreground, label: 'Body'),
            _ChartDotLabel(color: accents.purple.foreground, label: 'Soul'),
            _ChartDotLabel(color: accents.blue.foreground, label: 'Studies'),
          ],
        ),
      ],
    );
  }
}

class _ChartDotLabel extends StatelessWidget {
  const _ChartDotLabel({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: context.textTheme.labelSmall),
      ],
    );
  }
}

class _MultiLinePainter extends CustomPainter {
  _MultiLinePainter({
    required this.series,
    required this.colors,
    required this.gridColor,
  });

  final List<List<double>> series;
  final List<Color> colors;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const minVal = 40.0;
    const maxVal = 100.0;
    for (final guide in [0.0, 0.33, 0.66, 1.0]) {
      final y = size.height * guide;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = gridColor.withValues(alpha: 0.45)
          ..strokeWidth = 0.8,
      );
    }

    for (var s = 0; s < series.length; s++) {
      final data = series[s];
      final path = Path();
      final stepX = size.width / math.max(1, data.length - 1);
      for (var i = 0; i < data.length; i++) {
        final norm = ((data[i] - minVal) / (maxVal - minVal)).clamp(0.0, 1.0);
        final x = i * stepX;
        final y = size.height - norm * size.height;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors[s]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MultiLinePainter oldDelegate) =>
      oldDelegate.series != series;
}

/// Raw-value Distribution Histogram used inside Wheel Slice Detail cards.
class RawDistributionHistogram extends StatelessWidget {
  const RawDistributionHistogram({
    super.key,
    required this.title,
    required this.buckets,
    required this.accentColor,
  });

  final String title;
  final List<DistributionBucket> buckets;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    if (buckets.isEmpty) return const SizedBox.shrink();
    final maxCount = buckets.map((b) => b.count).reduce(math.max);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 112,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: buckets.map((b) {
              final factor = (b.count / math.max(1, maxCount)).clamp(0.08, 1.0);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${b.count}',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: b.isTarget ? FontWeight.w700 : FontWeight.w500,
                          color: b.isTarget
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 16,
                            height: double.infinity,
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: factor,
                                child: Container(
                                  width: 16,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: b.isTarget
                                          ? const [
                                              Color(0xFF9AD4FF),
                                              Color(0xFFE3F3FF),
                                            ]
                                          : [
                                              const Color(0xFF72B8F2)
                                                  .withValues(alpha: 0.90),
                                              const Color(0xFFCDE9FF)
                                                  .withValues(alpha: 0.85),
                                            ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: colorScheme.outlineVariant,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        b.label,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight:
                              b.isTarget ? FontWeight.w700 : FontWeight.w500,
                          color: b.isTarget
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        if (buckets.length >= 2) ...[
          const SizedBox(height: AppSpacing.md),
          SliceTrendLineChart(
            title: 'Trend over time',
            values: buckets.map((b) => b.count.toDouble()).toList(),
            labels: buckets.map((b) => b.label).toList(),
            accentColor: const Color(0xFF8CCBFF),
          ),
        ],
      ],
    );
  }
}

/// Smooth curved line trend chart with soft area fill for individual categories.
class SliceTrendLineChart extends StatelessWidget {
  const SliceTrendLineChart({
    super.key,
    required this.title,
    required this.values,
    required this.labels,
    required this.accentColor,
  });

  final String title;
  final List<double> values;
  final List<String> labels;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Progress',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 92,
          width: double.infinity,
          child: CustomPaint(
            painter: _SliceTrendPainter(
              values: values,
              lineColor: accentColor,
              gridColor: colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: labels
              .map(
                (l) => Text(
                  l,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _SliceTrendPainter extends CustomPainter {
  _SliceTrendPainter({
    required this.values,
    required this.lineColor,
    required this.gridColor,
  });

  final List<double> values;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minVal = values.reduce((a, b) => a < b ? a : b);
    final maxVal = values.reduce((a, b) => a > b ? a : b);
    final span = (maxVal - minVal) <= 0 ? 1.0 : (maxVal - minVal);
    final padY = 10.0;
    final usableH = size.height - padY * 2;
    final stepX = size.width / (values.length - 1);

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.6;
    canvas.drawLine(
      Offset(0, padY + usableH),
      Offset(size.width, padY + usableH),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, padY + usableH / 2),
      Offset(size.width, padY + usableH / 2),
      gridPaint,
    );

    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final norm = (values[i] - minVal) / span;
      pts.add(Offset(i * stepX, padY + usableH * (1 - norm * 0.85)));
    }

    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final midX = (pts[i].dx + pts[i + 1].dx) / 2;
      linePath.cubicTo(
        midX,
        pts[i].dy,
        midX,
        pts[i + 1].dy,
        pts[i + 1].dx,
        pts[i + 1].dy,
      );
    }

    final areaPath = Path.from(linePath)
      ..lineTo(pts.last.dx, padY + usableH)
      ..lineTo(pts.first.dx, padY + usableH)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, linePaint);

    final dotFill = Paint()..color = lineColor;
    final dotRing = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final p in pts) {
      canvas.drawCircle(p, 3.6, dotFill);
      canvas.drawCircle(p, 3.6, dotRing);
    }
  }

  @override
  bool shouldRepaint(covariant _SliceTrendPainter old) =>
      old.values != values || old.lineColor != lineColor;
}

/// Compact GitHub-style submission consistency heatmap (late entries count!).
class ConsistencyHeatmapGrid extends StatelessWidget {
  const ConsistencyHeatmapGrid({
    super.key,
    required this.dailyPoints,
    required this.mostConsistentWeekday,
  });

  final List<DailyCalendarPoint> dailyPoints;
  final String mostConsistentWeekday;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final semantic = context.semanticColors;
    final colorScheme = context.colorScheme;
    final recent = dailyPoints.length > 84
        ? dailyPoints.sublist(dailyPoints.length - 84)
        : dailyPoints;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: recent.map((p) {
            final color = switch (p.submissionState) {
              DaySubmissionState.onTime => accents.green.foreground,
              DaySubmissionState.late => accents.green.foreground.withValues(alpha: 0.48),
              DaySubmissionState.pending => semantic.warning,
              DaySubmissionState.missed || DaySubmissionState.future =>
                colorScheme.surfaceContainerHighest,
            };
            return Tooltip(
              message: '${p.date.day}/${p.date.month}: ${p.submissionState.label}',
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Most consistent day: $mostConsistentWeekday • Late entries still count toward consistency.',
          style: context.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Privacy-safe Leaderboard Rank History Line Chart (own rank only; lower = better).
class RankHistoryChart extends StatelessWidget {
  const RankHistoryChart({super.key, required this.points});

  final List<RankHistoryPoint> points;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final textTheme = context.textTheme;
    if (points.isEmpty) return const SizedBox.shrink();

    final bestRank = points.map((p) => p.rank).reduce(math.min);
    final latest = points.last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.xs,
          runSpacing: 2,
          children: [
            Text(
              'Current: #${latest.rank} of ${latest.totalParticipants}',
              style: textTheme.labelLarge?.copyWith(color: accents.yellow.foreground),
            ),
            Text(
              'Best: #$bestRank',
              style: textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 108,
          width: double.infinity,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: points.map((p) {
                final maxRank = points.map((e) => e.rank).reduce(math.max);
                final factor = (1.0 - (p.rank - 1) / math.max(1, maxRank)).clamp(0.25, 1.0);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('#${p.rank}', style: textTheme.labelSmall?.copyWith(fontSize: 10)),
                      const SizedBox(height: 4),
                      Container(
                        width: 24,
                        height: 48 * factor,
                        decoration: BoxDecoration(
                          color: accents.yellow.foreground.withValues(
                            alpha: p == latest ? 0.95 : 0.45,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(p.periodLabel, style: textTheme.labelSmall?.copyWith(fontSize: 10)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
