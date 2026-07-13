import 'app_lifecycle_state_bucket.dart';

/// Granularity at which samples get bucketed for a rollup.
enum AggregationPeriod { hourly, daily, weekly, monthly }

/// Rolled-up metrics for one time bucket (e.g. "2026-07-13 14:00") and one
/// app state (foreground/background/terminated).
class AggregateReport {
  AggregateReport({
    required this.bucketStart,
    required this.period,
    required this.state,
    required this.avgCpuPercent,
    required this.maxCpuPercent,
    required this.avgMemoryKb,
    required this.maxMemoryKb,
    required this.batteryDropPercent,
    required this.sampleCount,
    required this.apiCallCount,
    required this.apiErrorCount,
    required this.avgApiDurationMs,
    required this.totalApiBytes,
    required this.frameCount,
    required this.jankyFrameCount,
    required this.durationInStateMs,
  });

  final DateTime bucketStart;
  final AggregationPeriod period;
  final AppStateBucket state;

  final double avgCpuPercent;
  final double maxCpuPercent;
  final double avgMemoryKb;
  final double maxMemoryKb;

  /// Battery percentage points lost while the app was in this state, during
  /// this bucket. Positive = drained, negative = charged while in this state.
  final int batteryDropPercent;
  final int sampleCount;

  final int apiCallCount;
  final int apiErrorCount;
  final double avgApiDurationMs;
  final int totalApiBytes;

  final int frameCount;
  final int jankyFrameCount;
  double get jankRatio => frameCount == 0 ? 0 : jankyFrameCount / frameCount;

  final int durationInStateMs;
}
