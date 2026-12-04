import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A value on a time axis (series points, daily totals, nights of sleep).
typedef TimeValue = ({DateTime t, double v});

/// Smooth line over time with an optional min–max band (heart rate).
class TimeLineChart extends StatelessWidget {
  const TimeLineChart({
    super.key,
    required this.points,
    required this.color,
    this.band,
    this.height = 160,
    this.showAxes = true,
    this.valueFormat,
    this.timeFormat,
  });

  final List<TimeValue> points;
  final List<({DateTime t, double lo, double hi})>? band;
  final Color color;
  final double height;
  final bool showAxes;
  final String Function(double)? valueFormat;
  final DateFormat? timeFormat;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return SizedBox(height: height, child: const _NoData());
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    double x(DateTime t) => t.millisecondsSinceEpoch.toDouble();
    final lo = [...points.map((p) => p.v), ...?band?.map((b) => b.lo)].reduce(math.min);
    final hi = [...points.map((p) => p.v), ...?band?.map((b) => b.hi)].reduce(math.max);
    final pad = math.max((hi - lo) * 0.15, 1.0);
    final minX = x(points.first.t), maxX = math.max(x(points.last.t), minX + 1);
    final span = Duration(milliseconds: (maxX - minX).round());
    final fmt = timeFormat ??
        (span <= const Duration(hours: 26)
            ? DateFormat.Hm()
            : (span <= const Duration(days: 4) ? DateFormat('EEE HH:mm') : DateFormat('d MMM')));
    final vf = valueFormat ?? (v) => v.round().toString();

    // Break the line where the watch sent nothing (off the wrist, not synced) instead of drawing
    // a misleading straight (or curved) bridge across the gap.
    final gaps = <int>{};
    if (points.length > 2) {
      final steps = [for (var i = 1; i < points.length; i++) points[i].t.difference(points[i - 1].t).inSeconds]..sort();
      final typical = steps[steps.length ~/ 2];
      for (var i = 1; i < points.length; i++) {
        if (points[i].t.difference(points[i - 1].t).inSeconds > typical * 4) gaps.add(i);
      }
    }
    List<FlSpot> withGaps(List<FlSpot> spots) => [
          for (var i = 0; i < spots.length; i++) ...[if (gaps.contains(i)) FlSpot.nullSpot, spots[i]],
        ];

    LineChartBarData line(List<FlSpot> spots, {required Color c, double w = 2.5, BarAreaData? area}) => LineChartBarData(
          spots: spots.length == points.length ? withGaps(spots) : spots,
          isCurved: true,
          curveSmoothness: 0.2,
          preventCurveOverShooting: true,
          color: c,
          barWidth: w,
          // A line needs two neighbours; show a dot for isolated points so sparse data stays visible.
          dotData: FlDotData(
            show: w > 0,
            checkToShowDot: (spot, bar) {
              final i = bar.spots.indexOf(spot);
              bool empty(int j) => j < 0 || j >= bar.spots.length || bar.spots[j].isNull();
              return empty(i - 1) && empty(i + 1);
            },
            getDotPainter: (_, _, bar, _) => FlDotCirclePainter(radius: 3, color: c, strokeWidth: 0),
          ),
          belowBarData: area,
        );

    final bars = <LineChartBarData>[
      if (band != null && band!.isNotEmpty) ...[
        line([for (final b in band!) FlSpot(x(b.t), b.hi)], c: color.withValues(alpha: 0), w: 0),
        line([for (final b in band!) FlSpot(x(b.t), b.lo)], c: color.withValues(alpha: 0), w: 0),
      ],
      line([for (final p in points) FlSpot(x(p.t), p.v)],
          c: color,
          area: band == null
              ? BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [color.withValues(alpha: 0.25), color.withValues(alpha: 0)]),
                )
              : null),
    ];

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: (lo - pad).floorToDouble(),
          maxY: (hi + pad).ceilToDouble(),
          lineBarsData: bars,
          betweenBarsData: band != null && band!.isNotEmpty
              ? [BetweenBarsData(fromIndex: 0, toIndex: 1, color: color.withValues(alpha: 0.15))]
              : const [],
          gridData: FlGridData(
            show: showAxes,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: theme.dividerColor.withValues(alpha: 0.4), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            show: showAxes,
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxes,
                reservedSize: 40,
                getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                    ? const SizedBox.shrink()
                    : SideTitleWidget(meta: meta, child: Text(vf(v), style: TextStyle(fontSize: 11, color: muted))),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxes,
                reservedSize: 24,
                // Day-formatted axes need at least a day between labels or they repeat.
                interval: math.max((maxX - minX) / 4, 1),
                getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                    ? const SizedBox.shrink()
                    : SideTitleWidget(
                        meta: meta,
                        child: Text(fmt.format(DateTime.fromMillisecondsSinceEpoch(v.toInt())),
                            style: TextStyle(fontSize: 11, color: muted))),
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            enabled: showAxes,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => theme.colorScheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  s.barIndex == bars.length - 1
                      ? LineTooltipItem(
                          '${vf(s.y)}\n${DateFormat('d MMM, HH:mm').format(DateTime.fromMillisecondsSinceEpoch(s.x.toInt()))}',
                          TextStyle(color: theme.colorScheme.onInverseSurface, fontSize: 12))
                      : null,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One bar per day (steps, distance, sleep...).
class DailyBarChart extends StatelessWidget {
  const DailyBarChart({
    super.key,
    required this.days,
    required this.color,
    this.height = 160,
    this.showAxes = true,
    this.valueFormat,
    this.axisFormat,
    this.highlightLast = true,
  });

  final List<TimeValue> days;
  final Color color;
  final double height;
  final bool showAxes;
  final bool highlightLast;

  /// Tooltip format; [axisFormat] (compact) is used for the y-axis labels.
  final String Function(double)? valueFormat;
  final String Function(double)? axisFormat;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return SizedBox(height: height, child: const _NoData());
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final vf = valueFormat ?? (v) => NumberFormat.compact().format(v);
    final af = axisFormat ?? (v) => NumberFormat.compact().format(v);
    final maxV = days.map((d) => d.v).reduce(math.max);
    final n = days.length;
    final labelEvery = n <= 8 ? 1 : (n / 6).ceil();
    final barWidth = math.max(3.0, math.min(22.0, 220.0 / n));

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxV <= 0 ? 1 : maxV * 1.15,
          alignment: BarChartAlignment.spaceAround,
          barGroups: [
            for (var i = 0; i < n; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: days[i].v,
                  width: barWidth,
                  color: highlightLast && i == n - 1 ? color : color.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(barWidth / 2.5)),
                ),
              ]),
          ],
          gridData: FlGridData(
            show: showAxes,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: theme.dividerColor.withValues(alpha: 0.4), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            show: showAxes,
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxes,
                reservedSize: 40,
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : SideTitleWidget(meta: meta, child: Text(af(v), style: TextStyle(fontSize: 11, color: muted))),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxes,
                reservedSize: 24,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= n || (n - 1 - i) % labelEvery != 0) return const SizedBox.shrink();
                  final f = n <= 8 ? DateFormat.E() : DateFormat('d/M');
                  return SideTitleWidget(meta: meta, child: Text(f.format(days[i].t), style: TextStyle(fontSize: 11, color: muted)));
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            enabled: showAxes,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => theme.colorScheme.inverseSurface,
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${vf(rod.toY)}\n${DateFormat('EEE d MMM').format(days[group.x].t)}',
                TextStyle(color: theme.colorScheme.onInverseSurface, fontSize: 12),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoData extends StatelessWidget {
  const _NoData();
  @override
  Widget build(BuildContext context) => Center(
        child: Text('No data in this period', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}
