import '../aggregation/period_bucketing.dart';
import '../models/aggregate_report.dart';
import '../models/api_call_record.dart';
import '../models/app_lifecycle_state_bucket.dart';
import '../models/app_usage_sample.dart';
import '../models/jank_sample.dart';
import '../models/lifecycle_event.dart';
import '../models/metric_sample.dart';
import 'database.dart';

/// Read/write access to all collected data, plus the aggregation queries the
/// dashboard renders. Aggregation happens in Dart over raw rows rather than
/// SQL GROUP BY so that weekly/monthly bucketing and state-span splitting
/// (see [splitSpanAcrossBuckets]) stay in one place and stay testable.
class MetricsRepository {
  MetricsRepository(this._db);

  final PerformanceDatabase _db;

  Future<void> insertMetricSample(MetricSample sample) async {
    await _db.db.insert('metric_samples', sample.toMap()..remove('id'));
  }

  Future<void> insertApiCall(ApiCallRecord record) async {
    await _db.db.insert('api_call_records', record.toMap()..remove('id'));
  }

  Future<void> insertJank(JankSample sample) async {
    await _db.db.insert('jank_samples', sample.toMap()..remove('id'));
  }

  Future<void> insertLifecycleEvent(LifecycleEvent event) async {
    await _db.db.insert('lifecycle_events', event.toMap()..remove('id'));
  }

  Future<List<MetricSample>> queryMetricSamples({required DateTime from, required DateTime to}) async {
    final rows = await _db.db.query(
      'metric_samples',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [from.toUtc().millisecondsSinceEpoch, to.toUtc().millisecondsSinceEpoch],
      orderBy: 'timestamp ASC',
    );
    return rows.map((r) => MetricSample.fromMap(r)).toList();
  }

  Future<List<ApiCallRecord>> queryApiCalls({required DateTime from, required DateTime to, int? limit}) async {
    final rows = await _db.db.query(
      'api_call_records',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [from.toUtc().millisecondsSinceEpoch, to.toUtc().millisecondsSinceEpoch],
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return rows.map((r) => ApiCallRecord.fromMap(r)).toList();
  }

  Future<List<JankSample>> queryJankSamples({required DateTime from, required DateTime to}) async {
    final rows = await _db.db.query(
      'jank_samples',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [from.toUtc().millisecondsSinceEpoch, to.toUtc().millisecondsSinceEpoch],
      orderBy: 'timestamp ASC',
    );
    return rows.map((r) => JankSample.fromMap(r)).toList();
  }

  Future<void> insertAppUsageSamples(List<AppUsageSample> samples) async {
    if (samples.isEmpty) return;
    final batch = _db.db.batch();
    for (final sample in samples) {
      batch.insert('app_usage_samples', sample.toMap()..remove('id'));
    }
    await batch.commit(noResult: true);
  }

  /// History for one package's foreground time, one row per captured
  /// snapshot (see [PerformanceMonitor.refreshAppUsage]), ordered oldest first.
  Future<List<AppUsageSample>> queryAppUsageHistory({
    required String packageName,
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _db.db.query(
      'app_usage_samples',
      where: 'packageName = ? AND capturedAt >= ? AND capturedAt < ?',
      whereArgs: [packageName, from.toUtc().millisecondsSinceEpoch, to.toUtc().millisecondsSinceEpoch],
      orderBy: 'capturedAt ASC',
    );
    return rows.map((r) => AppUsageSample.fromMap(r)).toList();
  }

  Future<List<LifecycleEvent>> queryLifecycleEvents({required DateTime from, required DateTime to}) async {
    // Also pull the single event immediately before `from` so the first span
    // of the window has a known starting state instead of an artificial gap.
    final priorRows = await _db.db.query(
      'lifecycle_events',
      where: 'timestamp < ?',
      whereArgs: [from.toUtc().millisecondsSinceEpoch],
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    final windowRows = await _db.db.query(
      'lifecycle_events',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [from.toUtc().millisecondsSinceEpoch, to.toUtc().millisecondsSinceEpoch],
      orderBy: 'timestamp ASC',
    );
    return [...priorRows, ...windowRows].map((r) => LifecycleEvent.fromMap(r)).toList();
  }

  /// Builds a full rollup across [from, to) at the given [period], one
  /// [AggregateReport] per (bucket, state) combination that has any data.
  Future<List<AggregateReport>> aggregate({
    required AggregationPeriod period,
    required DateTime from,
    required DateTime to,
  }) async {
    final now = DateTime.now();
    final effectiveTo = to.isAfter(now) ? now : to;

    final durationMs = await _stateDurationsByBucket(period: period, from: from, to: effectiveTo);
    final metrics = await queryMetricSamples(from: from, to: effectiveTo);
    final apiCalls = await queryApiCalls(from: from, to: effectiveTo);
    final jank = await queryJankSamples(from: from, to: effectiveTo);

    final cpuSum = <_Key, double>{};
    final cpuMax = <_Key, double>{};
    final memSum = <_Key, double>{};
    final memMax = <_Key, double>{};
    final sampleCount = <_Key, int>{};
    final batteryFirst = <_Key, int>{};
    final batteryLast = <_Key, int>{};

    for (final m in metrics) {
      final key = _Key(floorToBucket(m.timestamp, period), m.state);
      cpuSum[key] = (cpuSum[key] ?? 0) + m.cpuPercent;
      cpuMax[key] = (cpuMax[key] ?? 0) < m.cpuPercent ? m.cpuPercent : (cpuMax[key] ?? 0);
      memSum[key] = (memSum[key] ?? 0) + m.memoryKb;
      memMax[key] = (memMax[key] ?? 0) < m.memoryKb ? m.memoryKb.toDouble() : (memMax[key] ?? 0);
      sampleCount[key] = (sampleCount[key] ?? 0) + 1;
      if (m.batteryPercent >= 0) {
        batteryFirst.putIfAbsent(key, () => m.batteryPercent);
        batteryLast[key] = m.batteryPercent;
      }
    }

    final apiCount = <_Key, int>{};
    final apiErrorCount = <_Key, int>{};
    final apiDurationSum = <_Key, int>{};
    final apiBytes = <_Key, int>{};

    for (final a in apiCalls) {
      final key = _Key(floorToBucket(a.timestamp, period), a.state);
      apiCount[key] = (apiCount[key] ?? 0) + 1;
      if (a.isError) apiErrorCount[key] = (apiErrorCount[key] ?? 0) + 1;
      apiDurationSum[key] = (apiDurationSum[key] ?? 0) + a.durationMs;
      apiBytes[key] = (apiBytes[key] ?? 0) + a.requestBytes + a.responseBytes;
    }

    final frameCount = <_Key, int>{};
    final jankyCount = <_Key, int>{};
    for (final j in jank) {
      final key = _Key(floorToBucket(j.timestamp, period), AppStateBucket.foreground);
      frameCount[key] = (frameCount[key] ?? 0) + 1;
      if (j.isJanky) jankyCount[key] = (jankyCount[key] ?? 0) + 1;
    }

    final allKeys = <_Key>{
      ...durationMs.keys,
      ...sampleCount.keys,
      ...apiCount.keys,
      ...frameCount.keys,
    };

    final reports = allKeys.map((key) {
      final n = sampleCount[key] ?? 0;
      final apiN = apiCount[key] ?? 0;
      final firstBat = batteryFirst[key];
      final lastBat = batteryLast[key];
      return AggregateReport(
        bucketStart: key.bucketStart,
        period: period,
        state: key.state,
        avgCpuPercent: n == 0 ? 0 : (cpuSum[key] ?? 0) / n,
        maxCpuPercent: cpuMax[key] ?? 0,
        avgMemoryKb: n == 0 ? 0 : (memSum[key] ?? 0) / n,
        maxMemoryKb: memMax[key] ?? 0,
        batteryDropPercent: (firstBat != null && lastBat != null) ? firstBat - lastBat : 0,
        sampleCount: n,
        apiCallCount: apiN,
        apiErrorCount: apiErrorCount[key] ?? 0,
        avgApiDurationMs: apiN == 0 ? 0 : (apiDurationSum[key] ?? 0) / apiN,
        totalApiBytes: apiBytes[key] ?? 0,
        frameCount: frameCount[key] ?? 0,
        jankyFrameCount: jankyCount[key] ?? 0,
        durationInStateMs: durationMs[key] ?? 0,
      );
    }).toList()
      ..sort((a, b) {
        final byBucket = a.bucketStart.compareTo(b.bucketStart);
        if (byBucket != 0) return byBucket;
        return a.state.index.compareTo(b.state.index);
      });

    return reports;
  }

  /// Reconstructs contiguous state spans from lifecycle events and splits
  /// each span across the buckets it crosses, summing milliseconds per
  /// (bucket, state).
  Future<Map<_Key, int>> _stateDurationsByBucket({
    required AggregationPeriod period,
    required DateTime from,
    required DateTime to,
  }) async {
    final events = await queryLifecycleEvents(from: from, to: to);
    final result = <_Key, int>{};
    if (events.isEmpty) return result;

    for (var i = 0; i < events.length; i++) {
      final spanStart = events[i].timestamp.isBefore(from) ? from : events[i].timestamp;
      final spanEndRaw = i + 1 < events.length ? events[i + 1].timestamp : to;
      final spanEnd = spanEndRaw.isAfter(to) ? to : spanEndRaw;
      if (!spanEnd.isAfter(spanStart)) continue;
      final state = events[i].toState;
      for (final entry in splitSpanAcrossBuckets(spanStart, spanEnd, period)) {
        final key = _Key(entry.key, state);
        result[key] = (result[key] ?? 0) + entry.value;
      }
    }
    return result;
  }
}

class _Key {
  _Key(this.bucketStart, this.state);
  final DateTime bucketStart;
  final AppStateBucket state;

  @override
  bool operator ==(Object other) =>
      other is _Key && other.bucketStart == bucketStart && other.state == state;

  @override
  int get hashCode => Object.hash(bucketStart, state);
}
