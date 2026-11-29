import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/face/mood_face.dart';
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
