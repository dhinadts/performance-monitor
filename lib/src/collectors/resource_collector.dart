import 'dart:async';

import '../../performance_monitor_platform_interface.dart';
import '../models/metric_sample.dart';
import '../storage/metrics_repository.dart';
import 'lifecycle_tracker.dart';

/// Periodically samples this process's CPU%, memory (PSS), and device
/// battery level/charging state, tagging each sample with the app's current
/// lifecycle state, and persists it.
///
/// CPU% is derived from two consecutive [NativeCpuSample] reads: the delta
/// in process CPU time divided by the delta in wall-clock time. It is NOT
/// divided by core count, matching how `top`/Android Studio's profiler
/// report single-process CPU (so a 4-threaded burst can read >100%).
class ResourceCollector {
  ResourceCollector(
    this._repository,
    this._lifecycleTracker, {
    this.sampleInterval = const Duration(seconds: 10),
  });

  final MetricsRepository _repository;
  final LifecycleTracker _lifecycleTracker;
  final Duration sampleInterval;

  Timer? _timer;
  NativeCpuSample? _lastCpuSample;

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(sampleInterval, (_) => _tick());
    unawaited(_tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick() async {
    try {
      final platform = PerformanceMonitorPlatform.instance;
      final cpuSample = await platform.getCpuSample();
      final memSample = await platform.getMemorySample();
      final batterySample = await platform.getBatterySample();

      final cpuPercent = _computeCpuPercent(cpuSample);
      _lastCpuSample = cpuSample;

      await _repository.insertMetricSample(MetricSample(
        timestamp: DateTime.now(),
        state: _lifecycleTracker.currentState,
        cpuPercent: cpuPercent,
        memoryKb: memSample.residentKb,
        batteryPercent: batterySample.levelPercent,
        isCharging: batterySample.isCharging,
      ));

      await _lifecycleTracker.heartbeat();
    } catch (_) {
      // Best-effort collection: a single failed sample (e.g. channel not
      // ready yet during startup) should not stop future sampling.
    }
  }

  double _computeCpuPercent(NativeCpuSample current) {
    final previous = _lastCpuSample;
    if (previous == null) return 0;
    final wallDeltaMicros = (current.elapsedRealtimeMillis - previous.elapsedRealtimeMillis) * 1000;
    if (wallDeltaMicros <= 0) return 0;
    final cpuDeltaMicros = current.processCpuTimeMicros - previous.processCpuTimeMicros;
    if (cpuDeltaMicros < 0) return 0;
    return (cpuDeltaMicros / wallDeltaMicros) * 100;
  }
}
