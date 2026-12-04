import '../api/models.dart';

/// One continuous stretch of sleep.
class SleepSession {
  const SleepSession(this.start, this.end);
  final DateTime start;
  final DateTime end;
  Duration get duration => end.difference(start);

  /// Nights are counted on the day you wake up.
  DateTime get night => DateTime(end.year, end.month, end.day);
}

const _minSession = Duration(minutes: 20);
const _maxSession = Duration(hours: 16);

/// Turns the watch's USER_ACTIVITY state changes (unit = state name, e.g. ASLEEP / PASSIVE /
/// EXERCISE) into sleep sessions: each ASLEEP runs until the next non-ASLEEP state.
/// A trailing ASLEEP with no wake-up yet is ignored (still sleeping or not synced).
List<SleepSession> sleepSessions(List<Sample> activity) {
  final sorted = [...activity]..sort((a, b) => a.start.compareTo(b.start));
  final out = <SleepSession>[];
  DateTime? asleepAt;
  for (final s in sorted) {
    final asleep = s.unit.toUpperCase() == 'ASLEEP';
    if (asleep) {
      asleepAt ??= s.start;
    } else if (asleepAt != null) {
      final d = s.start.difference(asleepAt);
      if (d >= _minSession && d <= _maxSession) out.add(SleepSession(asleepAt, s.start));
      asleepAt = null;
    }
  }
  return out;
}

/// Total sleep per night (wake-up day), oldest first.
List<MapEntry<DateTime, Duration>> sleepPerNight(List<SleepSession> sessions) {
  final m = <DateTime, Duration>{};
  for (final s in sessions) {
    m[s.night] = (m[s.night] ?? Duration.zero) + s.duration;
  }
  final out = m.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  return out;
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  return h == 0 ? '${m}m' : '${h}h ${m.toString().padLeft(2, '0')}m';
}
