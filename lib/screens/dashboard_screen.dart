import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../main.dart';
import '../metrics/catalog.dart';
import '../metrics/dashboard_data.dart';
import '../metrics/sleep.dart';
import '../widgets/app_shell.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Future<DashboardData>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= loadDashboard(SessionScope.of(context).api);
  }

  Future<void> _refresh() async {
    final f = loadDashboard(SessionScope.of(context).api);
    setState(() => _future = f);
    await f.catchError((_) => DashboardData(const [], DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final user = SessionScope.of(context).user;
    return Scaffold(
      appBar: AppBar(
        title: Text(user == null ? 'Today' : 'Hi, ${user.username}'),
        actions: [IconButton(tooltip: 'Refresh', onPressed: _refresh, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<DashboardData>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              final msg = snap.error is ApiException ? (snap.error as ApiException).message : 'Could not load your data.';
              return _Scrollable(children: [ErrorBanner(msg), const SizedBox(height: 12), FilledButton(onPressed: _refresh, child: const Text('Try again'))]);
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final data = snap.data!;
            if (data.isEmpty) return const _Scrollable(children: [_EmptyState()]);
            return _Scrollable(children: [
              _PrimaryGrid(metrics: data.primary),
              const SizedBox(height: 16),
              _MoreMetrics(more: data.more, missing: data.missing),
              const SizedBox(height: 8),
              Center(
                child: Text('Updated ${DateFormat.Hm().format(data.loadedAt)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _Scrollable extends StatelessWidget {
  const _Scrollable({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [PageBody(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(children: [
          Icon(Icons.watch, size: 56, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text('No health data yet', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Pair your watch and it will start sending heart rate, steps and sleep here. '
            'Cards appear as soon as there is data for them.',
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: () => context.go('/devices'), icon: const Icon(Icons.add), label: const Text('Pair a watch')),
        ]),
      ),
    );
  }
}

class _PrimaryGrid extends StatelessWidget {
  const _PrimaryGrid({required this.metrics});
  final List<MetricData> metrics;

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1000 ? 3 : (c.maxWidth >= 640 ? 2 : 1);
      final gap = 16.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final m in metrics) SizedBox(width: w, child: PrimaryCard(data: m)),
      ]);
    });
  }
}

/// Heart rate, steps or sleep: headline number, context line and a chart.
class PrimaryCard extends StatelessWidget {
  const PrimaryCard({super.key, required this.data});
  final MetricData data;

  @override
  Widget build(BuildContext context) {
    final def = data.def;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    late final String headline;
    late final String caption;
    late final Widget chart;

    if (def.type == sleepType) {
      final last = data.nights.last;
      final avg = data.nights.map((n) => n.value.inMinutes).reduce((a, b) => a + b) / data.nights.length;
      headline = formatDuration(last.value);
      caption = '${_dayLabel(last.key)} · ${data.nights.length > 1 ? 'avg ${formatDuration(Duration(minutes: avg.round()))}' : 'last recorded night'}';
      chart = DailyBarChart(
        days: [for (final n in _lastDays(data.nights.map((e) => (t: e.key, v: e.value.inMinutes / 60)).toList(), 7)) n],
        color: def.color,
        height: 120,
        showAxes: false,
        valueFormat: (v) => formatDuration(Duration(minutes: (v * 60).round())),
      );
    } else if (def.kind == MetricKind.reading) {
      final s = data.summary;
      final today = data.today;
      headline = s != null ? def.format(s.latestValue) : '–';
      caption = [
        if (s != null) timeAgo(s.last),
        if (today != null) 'today ${today.min.round()}–${today.max.round()} ${def.unit}',
      ].join(' · ');
      chart = data.recent.isEmpty
          ? SizedBox(height: 120, child: Center(child: Text('Nothing in the last 24 h', style: TextStyle(color: muted))))
          : TimeLineChart(
              points: [for (final p in data.recent) (t: p.t, v: p.avg)],
              color: def.color,
              height: 120,
              showAxes: false,
            );
    } else {
      final today = data.today;
      final avg = data.average;
      headline = def.format(today?.value ?? 0);
      caption = ['today', if (avg != null) 'avg ${def.format(avg)}'].join(' · ');
      chart = DailyBarChart(
        days: _lastDays([for (final d in data.days) (t: d.date, v: def.display(d.value))], 7),
        color: def.color,
        height: 120,
        showAxes: false,
        valueFormat: (v) => def.format(v / def.scale),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/metric/${def.type}'),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _IconBadge(icon: def.icon, color: def.color),
              const SizedBox(width: 10),
              Text(def.label, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              Icon(Icons.chevron_right, color: muted),
            ]),
            const SizedBox(height: 14),
            Text(headline, style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            const SizedBox(height: 2),
            Text(caption, style: TextStyle(color: muted)),
            const SizedBox(height: 14),
            chart,
          ]),
        ),
      ),
    );
  }
}

/// Pads the series so it always shows the last [n] calendar days (missing days are 0).
List<TimeValue> _lastDays(List<TimeValue> values, int n) {
  final today = DateTime.now();
  final byDay = {for (final v in values) DateTime(v.t.year, v.t.month, v.t.day): v.v};
  return [
    for (var i = n - 1; i >= 0; i--)
      () {
        final d = DateTime(today.year, today.month, today.day - i);
        return (t: d, v: byDay[d] ?? 0.0);
      }(),
  ];
}

String _dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'last night';
  if (diff == 1) return 'night before last';
  return DateFormat('EEE d MMM').format(d);
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      );
}

/// Secondary metrics, collapsed by default so the dashboard stays focused.
class _MoreMetrics extends StatelessWidget {
  const _MoreMetrics({required this.more, required this.missing});
  final List<MetricData> more;
  final List<MetricDef> missing;

  @override
  Widget build(BuildContext context) {
    if (more.isEmpty && missing.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: const PageStorageKey('more-metrics'),
          leading: const Icon(Icons.insights_outlined),
          title: const Text('More metrics'),
          subtitle: Text(more.isEmpty ? 'Nothing else recorded yet' : more.map((m) => m.def.label).join(', '),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          children: [
            for (final m in more) _MoreTile(data: m),
            if (missing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'Not recorded in the last $dashboardDays days: ${missing.map((d) => d.label).join(', ')}. '
                  'They appear automatically once your watch sends them.',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.data});
  final MetricData data;
  @override
  Widget build(BuildContext context) {
    final def = data.def;
    final today = data.today;
    final avg = data.average;
    final value = def.kind == MetricKind.reading && data.summary != null ? data.summary!.latestValue : (today?.value ?? 0);
    return ListTile(
      leading: _IconBadge(icon: def.icon, color: def.color),
      title: Text(def.label),
      subtitle: avg == null ? null : Text('${def.kind == MetricKind.reading ? 'avg' : 'daily avg'} ${def.format(avg)}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(def.format(value), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const Icon(Icons.chevron_right),
      ]),
      onTap: () => context.go('/metric/${def.type}'),
    );
  }
}
