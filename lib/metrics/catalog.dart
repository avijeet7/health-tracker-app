import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/models.dart';

/// How a metric is stored by the watch, which decides how it is aggregated and charted.
enum MetricKind {
  /// Point readings (heart rate): averaged, charted over time.
  reading,

  /// Running daily total re-sent through the day (STEPS_DAILY): the day's max is the total.
  dailyTotal,

  /// Amount per interval (STEPS): summed per day.
  interval,
}

class MetricDef {
  const MetricDef({
    required this.type,
    required this.label,
    required this.icon,
    required this.color,
    required this.kind,
    this.unit = '',
    this.scale = 1,
    this.decimals = 0,
    this.primary = false,
  });

  final String type;
  final String label;
  final IconData icon;
  final Color color;
  final MetricKind kind;

  /// Display unit, after multiplying stored values by [scale].
  final String unit;
  final double scale;
  final int decimals;

  /// Shown at the top of the dashboard (heart rate, steps, sleep).
  final bool primary;

  String get agg => switch (kind) { MetricKind.reading => 'avg', MetricKind.dailyTotal => 'max', MetricKind.interval => 'sum' };

  double display(double raw) => raw * scale;

  String format(double raw, {bool withUnit = true}) {
    final v = display(raw);
    final n = decimals == 0 ? NumberFormat.decimalPattern().format(v.round()) : v.toStringAsFixed(decimals);
    return withUnit && unit.isNotEmpty ? '$n $unit' : n;
  }
}

/// Synthetic type for sleep, derived from USER_ACTIVITY (ASLEEP → next non-ASLEEP state).
const sleepType = 'SLEEP';
const userActivityType = 'USER_ACTIVITY';

const _red = Color(0xFFE5484D);
const _green = Color(0xFF30A46C);
const _indigo = Color(0xFF6E56CF);
const _blue = Color(0xFF0090FF);
const _orange = Color(0xFFF76B15);
const _teal = Color(0xFF12A594);
const _brown = Color(0xFFAD7F58);

const knownMetrics = <MetricDef>[
  MetricDef(type: 'HEART_RATE', label: 'Heart rate', icon: Icons.favorite, color: _red, kind: MetricKind.reading, unit: 'bpm', primary: true),
  MetricDef(type: 'STEPS_DAILY', label: 'Steps', icon: Icons.directions_walk, color: _green, kind: MetricKind.dailyTotal, unit: 'steps', primary: true),
  MetricDef(type: sleepType, label: 'Sleep', icon: Icons.bedtime, color: _indigo, kind: MetricKind.interval, unit: 'h', primary: true),
  MetricDef(type: 'DISTANCE_DAILY', label: 'Distance', icon: Icons.straighten, color: _blue, kind: MetricKind.dailyTotal, unit: 'km', scale: 0.001, decimals: 2),
  MetricDef(type: 'CALORIES_DAILY', label: 'Active calories', icon: Icons.local_fire_department, color: _orange, kind: MetricKind.dailyTotal, unit: 'kcal'),
  MetricDef(type: 'FLOORS_DAILY', label: 'Floors', icon: Icons.stairs, color: _teal, kind: MetricKind.dailyTotal, unit: 'floors'),
  MetricDef(type: 'ELEVATION_GAIN_DAILY', label: 'Elevation gain', icon: Icons.terrain, color: _brown, kind: MetricKind.dailyTotal, unit: 'm'),
  // Per-interval variants, used only when the daily total isn't recorded.
  MetricDef(type: 'STEPS', label: 'Steps', icon: Icons.directions_walk, color: _green, kind: MetricKind.interval, unit: 'steps', primary: true),
  MetricDef(type: 'DISTANCE', label: 'Distance', icon: Icons.straighten, color: _blue, kind: MetricKind.interval, unit: 'km', scale: 0.001, decimals: 2),
  MetricDef(type: 'CALORIES', label: 'Active calories', icon: Icons.local_fire_department, color: _orange, kind: MetricKind.interval, unit: 'kcal'),
  MetricDef(type: 'FLOORS', label: 'Floors', icon: Icons.stairs, color: _teal, kind: MetricKind.interval, unit: 'floors'),
  MetricDef(type: 'ELEVATION_GAIN', label: 'Elevation gain', icon: Icons.terrain, color: _brown, kind: MetricKind.interval, unit: 'm'),
];

final _byType = {for (final m in knownMetrics) m.type: m};

MetricDef? metricFor(String type) => _byType[type];

/// A metric the app doesn't know yet (a newer watch build may send more): shown generically.
MetricDef genericMetric(TypeSummary s) => MetricDef(
      type: s.type,
      label: _titleCase(s.type),
      icon: Icons.monitor_heart_outlined,
      color: const Color(0xFF8D8D8D),
      kind: s.type.endsWith('_DAILY') ? MetricKind.dailyTotal : MetricKind.reading,
      unit: s.unit.toLowerCase() == 'count' ? '' : s.unit,
      decimals: 1,
    );

String _titleCase(String type) {
  final words = type.toLowerCase().replaceAll('_daily', '').split('_');
  final s = words.join(' ');
  return s.isEmpty ? type : s[0].toUpperCase() + s.substring(1);
}

/// Picks one metric per concept from what the server has: daily totals win over their
/// per-interval twins, USER_ACTIVITY becomes Sleep, and unknown types are kept generically.
List<MetricDef> metricsFromSummary(List<TypeSummary> summary) {
  final types = {for (final s in summary) s.type};
  final out = <MetricDef>[];
  for (final s in summary) {
    if (s.type == userActivityType) continue;
    final known = metricFor(s.type);
    if (known == null) {
      out.add(genericMetric(s));
      continue;
    }
    if (known.kind == MetricKind.interval && types.contains('${s.type}_DAILY')) continue;
    out.add(known);
  }
  if (types.contains(userActivityType)) out.add(metricFor(sleepType)!);
  int rank(MetricDef m) {
    final i = knownMetrics.indexWhere((k) => k.type == m.type);
    return i < 0 ? 1000 : i;
  }

  out.sort((a, b) => rank(a).compareTo(rank(b)));
  return out;
}
