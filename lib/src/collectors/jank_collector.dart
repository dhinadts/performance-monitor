import 'package:flutter/scheduler.dart';

import '../models/jank_sample.dart';
import '../storage/metrics_repository.dart';

/// Listens to Flutter's own frame timing stream (build + raster duration
/// per frame) and persists each frame as a [JankSample]. This is the only
/// UI-rendering data obtainable at all — it covers this app's own frames,
/// never another app's, since the OS gives no cross-process rendering API.
class JankCollector {
  JankCollector(this._repository);

  final MetricsRepository _repository;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void stop() {
    if (!_started) return;
    _started = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    final now = DateTime.now();
    for (final timing in timings) {
      final buildMicros = timing.buildDuration.inMicroseconds;
      final rasterMicros = timing.rasterDuration.inMicroseconds;
      _repository.insertJank(JankSample(
        timestamp: now,
        buildMicros: buildMicros,
        rasterMicros: rasterMicros,
        totalMicros: buildMicros + rasterMicros,
      ));
    }
  }
}
