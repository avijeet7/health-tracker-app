import 'package:flutter_timezone/flutter_timezone.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'catalog.dart';
import 'sleep.dart';

/// Everything one metric card needs.
class MetricData {
  MetricData({required this.def, required this.days, this.summary, this.recent = const [], this.nights = const []});

  final MetricDef def;

  /// One value per local day (oldest first), in stored units. For sleep: hours.
  final List<DailyValue> days;
  final TypeSummary? summary;

  /// Last 24 h for readings (heart rate).
  final List<SeriesPoint> recent;

  /// Sleep only.
  final List<MapEntry<DateTime, Duration>> nights;

  /// A metric is shown only when it has real data: any non-zero day in the window.
  bool get hasData => days.any((d) => d.value != 0) || recent.isNotEmpty;

  DailyValue? get today {
    if (days.isEmpty) return null;
    final now = DateTime.now();
    final last = days.last;
    return last.date.year == now.year && last.date.month == now.month && last.date.day == now.day ? last : null;
  }

  /// Average over days that have data.
  double? get average {
    final withData = days.where((d) => d.value != 0).toList();
    if (withData.isEmpty) return null;
    return withData.map((d) => d.value).reduce((a, b) => a + b) / withData.length;
  }
}

class DashboardData {
  DashboardData(this.metrics, this.loadedAt);
  final List<MetricData> metrics;
  final DateTime loadedAt;

  List<MetricData> get primary => metrics.where((m) => m.def.primary && m.hasData).toList();
  List<MetricData> get more => metrics.where((m) => !m.def.primary && m.hasData).toList();

  /// Known concepts the watch hasn't recorded (or only zeros) in the last 30 days.
  List<MetricDef> get missing {
    final shown = {for (final m in metrics.where((m) => m.hasData)) m.def.label};
    final seen = <String>{};
    return [
      for (final d in knownMetrics)
        if (!shown.contains(d.label) && seen.add(d.label)) d,
    ];
  }

  bool get isEmpty => metrics.every((m) => !m.hasData);
}

String? _tz;

Future<String?> localTimeZone() async {
  if (_tz != null) return _tz;
  try {
    _tz = (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {
    _tz = null; // server falls back to UTC
  }
  return _tz;
}

const dashboardDays = 30;

Future<MetricData> loadMetric(ApiClient api, MetricDef def, {TypeSummary? summary, int days = dashboardDays}) async {
  final tz = await localTimeZone();
  if (def.type == sleepType) {
    final now = DateTime.now();
    final activity = await api.samples(userActivityType, from: now.subtract(Duration(days: days + 1)), to: now, limit: 10000);
    final nights = sleepPerNight(sleepSessions(activity)).where((e) => now.difference(e.key).inDays < days).toList();
    return MetricData(
      def: def,
      summary: summary,
      nights: nights,
      days: [
        for (final n in nights)
          DailyValue(date: n.key, value: n.value.inMinutes / 60, min: 0, max: 0, count: 1),
      ],
    );
  }
  final dailyF = api.daily(def.type, agg: def.agg, days: days, tz: tz);
  final now = DateTime.now();
  final recentF = def.kind == MetricKind.reading
      ? api.series(def.type, now.subtract(const Duration(hours: 24)), now, bucketSeconds: 600)
      : Future.value(const <SeriesPoint>[]);
  return MetricData(def: def, summary: summary, days: await dailyF, recent: await recentF);
}

Future<DashboardData> loadDashboard(ApiClient api) async {
  final summary = await api.summary();
  final byType = {for (final s in summary) s.type: s};
  final defs = metricsFromSummary(summary);
  final metrics = await Future.wait([for (final d in defs) loadMetric(api, d, summary: byType[d.type])]);
  return DashboardData(metrics, DateTime.now());
}
