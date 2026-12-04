import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../main.dart';
import '../metrics/catalog.dart';
import '../metrics/dashboard_data.dart';
import '../metrics/sleep.dart';
import '../widgets/app_shell.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// Detail page for one metric: range picker, chart and stats.
class MetricScreen extends StatefulWidget {
  const MetricScreen({super.key, required this.type});
  final String type;
  @override
  State<MetricScreen> createState() => _MetricScreenState();
}

enum _Range {
  day('24 h', 1),
  week('7 days', 7),
  month('30 days', 30),
  quarter('90 days', 90);

  const _Range(this.label, this.days);
  final String label;
  final int days;
}

class _MetricScreenState extends State<MetricScreen> {
  late final MetricDef _def = metricFor(widget.type) ??
      MetricDef(
          type: widget.type,
          label: widget.type,
          icon: Icons.monitor_heart_outlined,
          color: const Color(0xFF8D8D8D),
          kind: widget.type.endsWith('_DAILY') ? MetricKind.dailyTotal : MetricKind.reading,
          decimals: 1);
  late _Range _range = _def.kind == MetricKind.reading ? _Range.day : _Range.week;
  Future<_Detail>? _future;

  List<_Range> get _ranges =>
      _def.kind == MetricKind.reading ? [_Range.day, _Range.week, _Range.month] : [_Range.week, _Range.month, _Range.quarter];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<_Detail> _load() async {
    final api = SessionScope.of(context).api;
    if (_def.kind == MetricKind.reading) {
      final now = DateTime.now();
      final from = now.subtract(Duration(days: _range.days));
      final bucket = switch (_range) { _Range.day => 300, _Range.week => 3600, _ => 4 * 3600 };
      final pts = await api.series(_def.type, from, now, bucketSeconds: bucket);
      return _Detail(points: pts, data: await loadMetric(api, _def, days: _range.days));
    }
    return _Detail(points: const [], data: await loadMetric(api, _def, days: _range.days));
  }

  void _setRange(_Range r) => setState(() {
        _range = r;
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Back', onPressed: () => context.go('/')),
        title: Row(children: [Icon(_def.icon, color: _def.color), const SizedBox(width: 10), Text(_def.label)]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          PageBody(
            maxWidth: 900,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<_Range>(
                segments: [for (final r in _ranges) ButtonSegment(value: r, label: Text(r.label))],
                selected: {_range},
                onSelectionChanged: (s) => _setRange(s.first),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 16),
              FutureBuilder<_Detail>(
                future: _future,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return ErrorBanner(snap.error is ApiException ? (snap.error as ApiException).message : 'Could not load data.');
                  }
                  if (!snap.hasData) return const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()));
                  return _body(context, snap.data!);
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, _Detail d) {
    final def = _def;
    if (def.type == sleepType) return _SleepBody(data: d.data, range: _range.days);

    final List<(String, String)> stats;
    final Widget chart;
    if (def.kind == MetricKind.reading) {
      final pts = d.points;
      if (pts.isEmpty) return const _NothingYet();
      final n = pts.fold<int>(0, (a, p) => a + p.count);
      final avg = pts.fold<double>(0, (a, p) => a + p.avg * p.count) / math.max(n, 1);
      stats = [
        ('Average', def.format(avg)),
        ('Lowest', def.format(pts.map((p) => p.min).reduce(math.min))),
        ('Highest', def.format(pts.map((p) => p.max).reduce(math.max))),
        ('Readings', NumberFormat.decimalPattern().format(n)),
      ];
      chart = TimeLineChart(
        points: [for (final p in pts) (t: p.t, v: p.avg)],
        band: [for (final p in pts) (t: p.t, lo: p.min, hi: p.max)],
        color: def.color,
        height: 260,
      );
    } else {
      final days = d.data.days.where((x) => x.value != 0).toList();
      if (days.isEmpty) return const _NothingYet();
      final total = days.fold<double>(0, (a, x) => a + x.value);
      final best = days.reduce((a, b) => a.value >= b.value ? a : b);
      stats = [
        ('Daily average', def.format(total / days.length)),
        ('Best day', '${def.format(best.value)}\n${DateFormat('EEE d MMM').format(best.date)}'),
        ('Total', def.format(total)),
        ('Days with data', '${days.length}'),
      ];
      chart = DailyBarChart(
        days: _fillDays(d.data.days, _range.days, def),
        color: def.color,
        height: 260,
        valueFormat: (v) => def.format(v / def.scale, withUnit: false),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(child: Padding(padding: const EdgeInsets.fromLTRB(8, 20, 16, 8), child: chart)),
      const SizedBox(height: 16),
      _StatsGrid(stats: stats),
    ]);
  }
}

List<TimeValue> _fillDays(List<DailyValue> values, int n, MetricDef def) {
  final today = DateTime.now();
  final byDay = {for (final v in values) v.date: def.display(v.value)};
  return [
    for (var i = n - 1; i >= 0; i--)
      () {
        final d = DateTime(today.year, today.month, today.day - i);
        return (t: d, v: byDay[d] ?? 0.0);
      }(),
  ];
}

class _Detail {
  _Detail({required this.points, required this.data});
  final List<SeriesPoint> points;
  final MetricData data;
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final List<(String, String)> stats;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 600 ? 4 : 2;
      final w = (c.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (final (label, value) in stats)
          SizedBox(
            width: w,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
      ]);
    });
  }
}

class _NothingYet extends StatelessWidget {
  const _NothingYet();
  @override
  Widget build(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: Text('No data in this period. Try a longer range.')),
        ),
      );
}

class _SleepBody extends StatelessWidget {
  const _SleepBody({required this.data, required this.range});
  final MetricData data;
  final int range;

  @override
  Widget build(BuildContext context) {
    final nights = data.nights;
    if (nights.isEmpty) return const _NothingYet();
    final theme = Theme.of(context);
    final mins = nights.map((n) => n.value.inMinutes).toList();
    final avg = mins.reduce((a, b) => a + b) / mins.length;
    final today = DateTime.now();
    final byNight = {for (final n in nights) n.key: n.value.inMinutes / 60};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
          child: DailyBarChart(
            days: [
              for (var i = range - 1; i >= 0; i--)
                () {
                  final d = DateTime(today.year, today.month, today.day - i);
                  return (t: d, v: byNight[d] ?? 0.0);
                }(),
            ],
            color: data.def.color,
            height: 260,
            valueFormat: (v) => formatDuration(Duration(minutes: (v * 60).round())),
            axisFormat: (v) => '${v.round()}h',
          ),
        ),
      ),
      const SizedBox(height: 16),
      _StatsGrid(stats: [
        ('Average', formatDuration(Duration(minutes: avg.round()))),
        ('Longest', formatDuration(Duration(minutes: mins.reduce(math.max)))),
        ('Shortest', formatDuration(Duration(minutes: mins.reduce(math.min)))),
        ('Nights', '${nights.length}'),
      ]),
      const SizedBox(height: 12),
      Text('Sleep is measured from when your watch detects you falling asleep until it sees you awake again. '
              'Naps shorter than 20 minutes are left out.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    ]);
  }
}
