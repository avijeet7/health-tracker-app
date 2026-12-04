import 'package:flutter_test/flutter_test.dart';
import 'package:health_tracker/api/models.dart';
import 'package:health_tracker/metrics/catalog.dart';
import 'package:health_tracker/metrics/sleep.dart';

Sample activity(String state, DateTime t) => Sample(type: userActivityType, value: 1, unit: state, start: t, end: t);

TypeSummary summary(String type, {String unit = ''}) => TypeSummary(
    type: type, unit: unit, count: 1, first: DateTime(2026, 12, 1), last: DateTime(2026, 12, 4), latestValue: 1);

void main() {
  group('sleepSessions', () {
    test('ASLEEP runs until the next non-ASLEEP state and counts for the wake-up day', () {
      final s = sleepSessions([
        activity('PASSIVE', DateTime(2026, 12, 2, 21)),
        activity('ASLEEP', DateTime(2026, 12, 2, 23, 0)),
        activity('ASLEEP', DateTime(2026, 12, 3, 2, 0)), // repeated state doesn't restart the session
        activity('PASSIVE', DateTime(2026, 12, 3, 6, 43)),
      ]);
      expect(s, hasLength(1));
      expect(s.single.duration, const Duration(hours: 7, minutes: 43));
      expect(s.single.night, DateTime(2026, 12, 3));
    });

    test('ignores very short or open-ended sessions and works on unsorted input', () {
      final s = sleepSessions([
        activity('ACTIVE', DateTime(2026, 12, 3, 13, 10)),
        activity('ASLEEP', DateTime(2026, 12, 3, 13, 0)), // 10 min: too short
        activity('ASLEEP', DateTime(2026, 12, 3, 23)), // no wake-up yet
      ]);
      expect(s, isEmpty);
    });

    test('sleepPerNight adds up naps and nights on the same day', () {
      final nights = sleepPerNight([
        SleepSession(DateTime(2026, 12, 2, 23), DateTime(2026, 12, 3, 6)),
        SleepSession(DateTime(2026, 12, 3, 14), DateTime(2026, 12, 3, 14, 30)),
      ]);
      expect(nights.single.key, DateTime(2026, 12, 3));
      expect(nights.single.value, const Duration(hours: 7, minutes: 30));
      expect(formatDuration(nights.single.value), '7h 30m');
    });
  });

  group('metricsFromSummary', () {
    test('prefers daily totals, turns USER_ACTIVITY into Sleep, keeps primary order', () {
      final m = metricsFromSummary([
        summary('STEPS'),
        summary('STEPS_DAILY'),
        summary('CALORIES'),
        summary('USER_ACTIVITY'),
        summary('HEART_RATE', unit: 'BPM'),
        summary('SPO2', unit: '%'),
      ]).map((d) => d.type).toList();
      expect(m, ['HEART_RATE', 'STEPS_DAILY', 'SLEEP', 'CALORIES', 'SPO2']);
    });

    test('unknown types get a readable generic definition', () {
      final d = genericMetric(summary('RESTING_HEART_RATE_DAILY', unit: 'BPM'));
      expect(d.label, 'Resting heart rate');
      expect(d.kind, MetricKind.dailyTotal);
    });

    test('formatting applies scale and unit', () {
      final distance = metricFor('DISTANCE_DAILY')!;
      expect(distance.format(1234), '1.23 km');
      expect(metricFor('STEPS_DAILY')!.format(12345), '12,345 steps');
    });
  });
}
