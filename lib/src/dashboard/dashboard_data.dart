import '../models/aggregate_report.dart';
import '../models/app_lifecycle_state_bucket.dart';
import '../performance_monitor_controller.dart';

/// How far back the dashboard looks, driven by the selected [AggregationPeriod].
DateTime rangeStartFor(AggregationPeriod period, DateTime now) {
  switch (period) {
    case AggregationPeriod.hourly:
      return now.subtract(const Duration(hours: 24));
    case AggregationPeriod.daily:
      return now.subtract(const Duration(days: 14));
    case AggregationPeriod.weekly:
      return now.subtract(const Duration(days: 7 * 12));
    case AggregationPeriod.monthly:
      return now.subtract(const Duration(days: 365));
  }
}

/// Fetches the raw aggregate rows for the dashboard's current period/range.
Future<List<AggregateReport>> loadDashboardReports(PerformanceMonitor monitor, AggregationPeriod period) {
  final now = DateTime.now();
  return monitor.aggregate(period: period, from: rangeStartFor(period, now), to: now);
}

/// Convenience totals across every bucket for one state, used by the summary cards.
class StateTotals {
  StateTotals({
    required this.state,
    required this.avgCpuPercent,
    required this.avgMemoryKb,
    required this.batteryDropPercent,
    required this.apiCallCount,
    required this.apiErrorCount,
    required this.jankRatio,
    required this.durationMs,
  });

  final AppStateBucket state;
  final double avgCpuPercent;
  final double avgMemoryKb;
  final int batteryDropPercent;
  final int apiCallCount;
  final int apiErrorCount;
  final double jankRatio;
  final int durationMs;

  factory StateTotals.from(AppStateBucket state, List<AggregateReport> reports) {
    final rows = reports.where((r) => r.state == state).toList();
    if (rows.isEmpty) {
      return StateTotals(
        state: state,
        avgCpuPercent: 0,
        avgMemoryKb: 0,
        batteryDropPercent: 0,
        apiCallCount: 0,
        apiErrorCount: 0,
        jankRatio: 0,
        durationMs: 0,
      );
    }
    final totalSamples = rows.fold<int>(0, (sum, r) => sum + r.sampleCount);
    final weightedCpu = rows.fold<double>(0, (sum, r) => sum + r.avgCpuPercent * r.sampleCount);
    final weightedMem = rows.fold<double>(0, (sum, r) => sum + r.avgMemoryKb * r.sampleCount);
    final totalFrames = rows.fold<int>(0, (sum, r) => sum + r.frameCount);
    final totalJanky = rows.fold<int>(0, (sum, r) => sum + r.jankyFrameCount);
    return StateTotals(
      state: state,
      avgCpuPercent: totalSamples == 0 ? 0 : weightedCpu / totalSamples,
      avgMemoryKb: totalSamples == 0 ? 0 : weightedMem / totalSamples,
      batteryDropPercent: rows.fold<int>(0, (sum, r) => sum + r.batteryDropPercent),
      apiCallCount: rows.fold<int>(0, (sum, r) => sum + r.apiCallCount),
      apiErrorCount: rows.fold<int>(0, (sum, r) => sum + r.apiErrorCount),
      jankRatio: totalFrames == 0 ? 0 : totalJanky / totalFrames,
      durationMs: rows.fold<int>(0, (sum, r) => sum + r.durationInStateMs),
    );
  }
}
