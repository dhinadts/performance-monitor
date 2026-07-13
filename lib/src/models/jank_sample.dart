import 'app_lifecycle_state_bucket.dart';

/// One rendered frame's timing, captured via [SchedulerBinding]'s timings callback.
///
/// Only meaningful while the app is in the foreground and actually drawing;
/// jank cannot be measured while backgrounded.
class JankSample {
  JankSample({
    this.id,
    required this.timestamp,
    required this.buildMicros,
    required this.rasterMicros,
    required this.totalMicros,
  });

  final int? id;
  final DateTime timestamp;
  final int buildMicros;
  final int rasterMicros;
  final int totalMicros;

  /// Frames slower than this are considered janky (60fps budget = 16.6ms/frame).
  static const int jankThresholdMicros = 16700;

  bool get isJanky => totalMicros > jankThresholdMicros;

  AppStateBucket get state => AppStateBucket.foreground;

  Map<String, Object?> toMap() => {
        'id': id,
        'timestamp': timestamp.toUtc().millisecondsSinceEpoch,
        'buildMicros': buildMicros,
        'rasterMicros': rasterMicros,
        'totalMicros': totalMicros,
      };

  factory JankSample.fromMap(Map<String, Object?> map) => JankSample(
        id: map['id'] as int?,
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int, isUtc: true).toLocal(),
        buildMicros: map['buildMicros'] as int,
        rasterMicros: map['rasterMicros'] as int,
        totalMicros: map['totalMicros'] as int,
      );
}
