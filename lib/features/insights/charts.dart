import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/face/mood_face.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/pattern_calculator.dart';

/// Runs once from 0 to 1 when the widget appears. With reduce-motion on the
/// framework shortens it to almost nothing.
mixin _PlayOnce<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController play;

  Duration get playDuration;

  @override
  void initState() {
    super.initState();
    play = AnimationController(vsync: this, duration: playDuration)..forward();
  }

  @override
  void dispose() {
    play.dispose();
    super.dispose();
  }
}

/// Mood over time. The line draws itself from left to right in 800ms.
class TrendChart extends StatefulWidget {
  const TrendChart({super.key, required this.points});

  /// One point per day, oldest first.
  final List<DayPoint> points;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart>
    with SingleTickerProviderStateMixin, _PlayOnce {
  @override
  Duration get playDuration => const Duration(milliseconds: 800);

  static const _height = 190.0;
  static const _axisSpace = 28.0;

  String _label(int index) {
    final points = widget.points;
    final day = points[index].day;
    if (points.length <= 7) {
      return weekdayShort[day.weekday - 1].substring(0, 1);
    }
    // Longer ranges: one label a week, counted back from today.
    if ((points.length - 1 - index) % 7 != 0) return '';
    return '${day.day} ${monthShort[day.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final points = widget.points;
    final spots = [
      for (final (index, point) in points.indexed)
        if (point.score case final score?) FlSpot(index.toDouble(), score),
    ];

    if (spots.isEmpty) {
      return SizedBox(
        height: _height,
        child: Center(
          child: Text(
            'No check-ins in this range yet',
            style: AppText.muted(context, size: 13),
          ),
        ),
      );
    }

    final labelStyle = jakarta(
      size: 10,
      weight: FontWeight.w700,
      color: palette.muted,
    );

    final chart = LineChart(
      duration: Duration.zero,
      LineChartData(
        minX: 0,
        maxX: math.max(points.length - 1, 1).toDouble(),
        minY: 0.6,
        maxY: 5.4,
        // Grid lines at scores 1, 3 and 5.
        baselineY: 1,
        clipData: const FlClipData.none(),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 2,
          getDrawingHorizontalLine: (_) => FlLine(
            color: palette.muted.withValues(alpha: 0.2),
            strokeWidth: 1,
            dashArray: const [4, 5],
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _axisSpace,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index != value || index < 0 || index >= points.length) {
                  return const SizedBox.shrink();
                }
                final label = _label(index);
                if (label.isEmpty) return const SizedBox.shrink();
                return SideTitleWidget(
                  meta: meta,
                  space: 10,
                  child: Text(label, style: labelStyle),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.ink,
            tooltipBorderRadius: BorderRadius.circular(12),
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (touched) => [
              for (final spot in touched)
                LineTooltipItem(
                  '${points[spot.x.round()].mood?.label ?? ''}\n',
                  jakarta(
                    size: 13,
                    weight: FontWeight.w800,
                    color: Colors.white,
                  ),
                  children: [
                    TextSpan(
                      text: formatDayShort(points[spot.x.round()].day),
                      style: jakarta(
                        size: 11,
                        weight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.3,
            preventCurveOverShooting: true,
            color: AppColors.primary,
            barWidth: 3.5,
            isStrokeCapRound: true,
            isStrokeJoinRound: true,
            // A flat wash under the line, not a gradient.
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.1),
            ),
            dotData: FlDotData(
              getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                radius: points.length <= 7 ? 5.5 : 3.2,
                color: points[spot.x.round()].mood?.color ?? AppColors.primary,
                strokeWidth: points.length <= 7 ? 2.5 : 1.5,
                strokeColor: palette.surface,
              ),
            ),
          ),
        ],
      ),
    );

    return RepaintBoundary(
      child: SizedBox(
        height: _height,
        child: Row(
          children: [
            // Faces instead of numbers on the vertical axis.
            const Padding(
              padding: EdgeInsets.only(bottom: _axisSpace, top: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  StaticMoodFace(mood: MoodType.great, size: 22, simple: true),
                  StaticMoodFace(mood: MoodType.okay, size: 22, simple: true),
                  StaticMoodFace(mood: MoodType.angry, size: 22, simple: true),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AnimatedBuilder(
                animation: play,
                builder: (context, child) => ClipRect(
                  clipper: _WipeClipper(
                    Curves.easeInOutCubic.transform(play.value),
                  ),
                  child: child,
                ),
                child: chart,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reveals its child from the left edge.
class _WipeClipper extends CustomClipper<Rect> {
  const _WipeClipper(this.progress);

  final double progress;

  @override
  Rect getClip(Size size) {
    // Room around the chart so dots and tooltips at the edges are not cut.
    const margin = 24.0;
    return Rect.fromLTRB(
      -margin,
      -margin,
      -margin + (size.width + margin * 2) * progress,
      size.height + margin,
    );
  }

  @override
  bool shouldReclip(_WipeClipper oldClipper) => oldClipper.progress != progress;
}

/// How often each mood was logged, as a donut that sweeps in clockwise.
class DonutChart extends StatefulWidget {
  const DonutChart({super.key, required this.distribution});

  final Map<MoodType, int> distribution;

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart>
    with SingleTickerProviderStateMixin, _PlayOnce {
  @override
  Duration get playDuration => const Duration(milliseconds: 900);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final distribution = widget.distribution;
    final total = distribution.values.fold(0, (sum, count) => sum + count);

    if (total == 0) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'No check-ins in this range yet',
            style: AppText.muted(context, size: 13),
          ),
        ),
      );
    }

    return Row(
      children: [
        RepaintBoundary(
          child: SizedBox.square(
            dimension: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: play,
                  builder: (context, child) => ClipPath(
                    clipper: _SweepClipper(Motion.curve.transform(play.value)),
                    child: child,
                  ),
                  child: PieChart(
                    duration: Duration.zero,
                    PieChartData(
                      startDegreeOffset: -90,
                      centerSpaceRadius: 40,
                      sectionsSpace: distribution.length > 1 ? 3 : 0,
                      pieTouchData: PieTouchData(enabled: false),
                      sections: [
                        for (final MapEntry(key: mood, value: count)
                            in distribution.entries)
                          PieChartSectionData(
                            value: count.toDouble(),
                            color: mood.color,
                            radius: 24,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CountUp(
                      value: total.toDouble(),
                      style: jakarta(
                        size: 22,
                        weight: FontWeight.w800,
                        color: palette.text,
                        height: 1,
                      ),
                    ),
                    Text(
                      total == 1 ? 'entry' : 'entries',
                      style: AppText.muted(context, size: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            children: [
              for (final MapEntry(key: mood, value: count)
                  in distribution.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: mood.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          mood.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: jakarta(
                            size: 13,
                            weight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                      ),
                      CountUp(
                        value: count / total * 100,
                        suffix: '%',
                        style: jakarta(
                          size: 13,
                          weight: FontWeight.w800,
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A pie slice that grows clockwise from 12 o'clock.
class _SweepClipper extends CustomClipper<Path> {
  const _SweepClipper(this.progress);

  final double progress;

  @override
  Path getClip(Size size) {
    if (progress >= 0.999) return Path()..addRect(Offset.zero & size);
    final center = size.center(Offset.zero);
    return Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: size.longestSide),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
      )
      ..close();
  }

  @override
  bool shouldReclip(_SweepClipper oldClipper) =>
      oldClipper.progress != progress;
}

/// Four bars: average mood in the morning, afternoon, evening and at night.
class DayPartBars extends StatelessWidget {
  const DayPartBars({super.key, required this.parts});

  final List<DayPartInsight> parts;

  static const _barHeight = 84.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, insight) in parts.indexed)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: _barHeight,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: _Bar(
                      // Scores run from 1 to 5.
                      fraction: insight.average == null
                          ? 0.06
                          : ((insight.average! - 0.4) / 4.6).clamp(0.1, 1.0),
                      color: insight.average == null
                          ? palette.muted.withValues(alpha: 0.25)
                          : MoodType.nearestTo(insight.average!).color,
                      delay: Motion.stagger * index,
                      maxHeight: _barHeight,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  insight.average?.toStringAsFixed(1) ?? '–',
                  style: jakarta(
                    size: 13,
                    weight: FontWeight.w800,
                    color: palette.text,
                  ),
                ),
                Text(
                  insight.part.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.muted(context, size: 10),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.color,
    required this.delay,
    required this.maxHeight,
  });

  final double fraction;
  final Color color;
  final Duration delay;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      width: 30,
      height: maxHeight * fraction,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
    );
    if (context.reduceMotion) return bar;
    // Grow from the baseline, each bar a beat after the one before.
    final total = Motion.hero + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Motion.springCurve),
      builder: (context, t, child) => Transform.scale(
        scaleY: t.clamp(0.0, 1.2),
        alignment: Alignment.bottomCenter,
        child: child,
      ),
      child: bar,
    );
  }
}

/// The whole year, one small square per day, coloured by that day's mood.
/// Months run left to right, days top to bottom.
class YearPixels extends StatefulWidget {
  const YearPixels({
    super.key,
    required this.year,
    required this.byDay,
    this.dimmed = false,
  });

  final int year;
  final Map<String, List<MoodEntry>> byDay;

  /// Draws the grid faintly, as a teaser behind the premium lock.
  final bool dimmed;

  @override
  State<YearPixels> createState() => _YearPixelsState();
}

class _YearPixelsState extends State<YearPixels>
    with SingleTickerProviderStateMixin, _PlayOnce {
  @override
  Duration get playDuration => const Duration(milliseconds: 1100);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // Resolve each day's colour once per build, not on every painted frame.
    final colors = <int, Color>{};
    for (var month = 1; month <= 12; month++) {
      final days = DateTime(widget.year, month + 1, 0).day;
      for (var day = 1; day <= days; day++) {
        final entries =
            widget.byDay[dayKeyOf(DateTime(widget.year, month, day))];
        final mood = entries == null
            ? null
            : PatternCalculator.dominantMood(entries);
        colors[month * 100 + day] =
            mood?.color ?? palette.muted.withValues(alpha: 0.16);
      }
    }

    return Column(
      children: [
        Row(
          children: [
            for (final name in monthShort)
              Expanded(
                child: Text(
                  name.substring(0, 1),
                  textAlign: TextAlign.center,
                  style: AppText.label(context),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        RepaintBoundary(
          child: AspectRatio(
            // 12 columns by 31 rows of slightly wide cells.
            aspectRatio: 12 / (31 * 0.56),
            child: CustomPaint(
              painter: _PixelsPainter(
                colors: colors,
                opacity: widget.dimmed ? 0.35 : 1,
                progress: play,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PixelsPainter extends CustomPainter {
  _PixelsPainter({
    required this.colors,
    required this.opacity,
    required this.progress,
  }) : super(repaint: progress);

  /// Keyed by `month * 100 + day`.
  final Map<int, Color> colors;
  final double opacity;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / 12;
    final cellH = size.height / 31;
    const gap = 2.0;
    final paint = Paint();
    final t = progress.value;

    for (final MapEntry(key: id, value: color) in colors.entries) {
      final month = id ~/ 100;
      final day = id % 100;
      // The grid fills in as a diagonal wave from the top-left corner.
      final order = ((month - 1) / 11 + (day - 1) / 30) / 2;
      final appear = ((t * 1.6 - order) / 0.6).clamp(0.0, 1.0);
      if (appear <= 0) continue;
      paint.color = color.withValues(alpha: color.a * opacity * appear);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (month - 1) * cellW + gap / 2,
            (day - 1) * cellH + gap / 2,
            cellW - gap,
            cellH - gap,
          ),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PixelsPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.opacity != opacity;
}
