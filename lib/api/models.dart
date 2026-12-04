DateTime _t(Object? v) => DateTime.parse(v as String).toLocal();

class User {
  const User({required this.id, required this.username, required this.email});
  factory User.fromJson(Map<String, dynamic> j) =>
      User(id: (j['id'] as num).toInt(), username: j['username'] as String, email: j['email'] as String? ?? '');
  final int id;
  final String username;
  final String email;
}

class Device {
  const Device({required this.id, required this.deviceId, required this.name, required this.created, this.lastSeen});
  factory Device.fromJson(Map<String, dynamic> j) => Device(
        id: (j['id'] as num).toInt(),
        deviceId: j['device_id'] as String,
        name: (j['name'] as String?)?.isNotEmpty == true ? j['name'] as String : 'Watch',
        created: _t(j['created']),
        lastSeen: j['last_seen'] == null ? null : _t(j['last_seen']),
      );
  final int id;
  final String deviceId;
  final String name;
  final DateTime created;
  final DateTime? lastSeen;
}

class TypeSummary {
  const TypeSummary(
      {required this.type, required this.unit, required this.count, required this.first, required this.last, required this.latestValue});
  factory TypeSummary.fromJson(Map<String, dynamic> j) => TypeSummary(
        type: j['type'] as String,
        unit: j['unit'] as String? ?? '',
        count: (j['count'] as num).toInt(),
        first: _t(j['first']),
        last: _t(j['last']),
        latestValue: (j['latest_value'] as num).toDouble(),
      );
  final String type;
  final String unit;
  final int count;
  final DateTime first;
  final DateTime last;
  final double latestValue;
}

class SeriesPoint {
  const SeriesPoint({required this.t, required this.avg, required this.min, required this.max, required this.count});
  factory SeriesPoint.fromJson(Map<String, dynamic> j) => SeriesPoint(
        t: _t(j['t']),
        avg: (j['avg'] as num).toDouble(),
        min: (j['min'] as num).toDouble(),
        max: (j['max'] as num).toDouble(),
        count: (j['count'] as num).toInt(),
      );
  final DateTime t;
  final double avg, min, max;
  final int count;
}

class DailyValue {
  const DailyValue({required this.date, required this.value, required this.min, required this.max, required this.count});
  factory DailyValue.fromJson(Map<String, dynamic> j) => DailyValue(
        date: DateTime.parse(j['date'] as String),
        value: (j['value'] as num).toDouble(),
        min: (j['min'] as num).toDouble(),
        max: (j['max'] as num).toDouble(),
        count: (j['count'] as num).toInt(),
      );

  /// Local calendar day (midnight, no time zone conversion).
  final DateTime date;
  final double value, min, max;
  final int count;
}

class Sample {
  const Sample({required this.type, required this.value, required this.unit, required this.start, required this.end});
  factory Sample.fromJson(Map<String, dynamic> j) => Sample(
        type: j['type'] as String,
        value: (j['value'] as num).toDouble(),
        unit: j['unit'] as String? ?? '',
        start: _t(j['start']),
        end: _t(j['end']),
      );
  final String type;
  final double value;
  final String unit;
  final DateTime start;
  final DateTime end;
}
