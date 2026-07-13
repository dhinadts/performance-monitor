import 'app_lifecycle_state_bucket.dart';

/// A single point-in-time CPU/memory/battery reading for the host app's own process.
class MetricSample {
  MetricSample({
    this.id,
    required this.timestamp,
    required this.state,
    required this.cpuPercent,
    required this.memoryKb,
    required this.batteryPercent,
    required this.isCharging,
  });

  final int? id;
  final DateTime timestamp;
  final AppStateBucket state;

  /// Percent of a single core consumed by this process since the previous sample.
  /// Can exceed 100 on multi-threaded work; divide by core count to normalize
  /// against total device capacity.
  final double cpuPercent;
  final int memoryKb;

  /// -1 when unavailable (e.g. simulator).
  final int batteryPercent;
  final bool isCharging;

  Map<String, Object?> toMap() => {
        'id': id,
        'timestamp': timestamp.toUtc().millisecondsSinceEpoch,
        'state': state.name,
        'cpuPercent': cpuPercent,
        'memoryKb': memoryKb,
        'batteryPercent': batteryPercent,
        'isCharging': isCharging ? 1 : 0,
      };

  factory MetricSample.fromMap(Map<String, Object?> map) => MetricSample(
        id: map['id'] as int?,
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int, isUtc: true).toLocal(),
        state: AppStateBucket.values.byName(map['state'] as String),
        cpuPercent: (map['cpuPercent'] as num).toDouble(),
        memoryKb: map['memoryKb'] as int,
        batteryPercent: map['batteryPercent'] as int,
        isCharging: (map['isCharging'] as int) == 1,
      );
}
