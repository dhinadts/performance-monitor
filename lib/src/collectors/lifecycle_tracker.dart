import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/app_lifecycle_state_bucket.dart';
import '../models/lifecycle_event.dart';
import '../storage/database.dart';
import '../storage/metrics_repository.dart';

/// Tracks foreground/background transitions via [WidgetsBindingObserver], and
/// infers a `terminated` span on the *next* cold start covering the gap
/// since the app was last known to be alive.
///
/// Neither Flutter nor the underlying OS reliably calls back when a process
/// is actually killed (swipe-away, OOM kill, force-stop all skip app code),
/// so a periodic heartbeat row is persisted to SQLite (see
/// [PerformanceDatabase.writeHeartbeat]); on the next cold start, a gap
/// between that row's timestamp and "now" is attributed to `terminated`.
/// This slightly overcounts terminated time if the heartbeat interval is
/// long, since the true kill could have happened anywhere in that gap.
class LifecycleTracker with WidgetsBindingObserver {
  LifecycleTracker(this._db, this._repository);

  final PerformanceDatabase _db;
  final MetricsRepository _repository;
  final _stateController = StreamController<AppStateBucket>.broadcast();

  AppStateBucket _currentState = AppStateBucket.foreground;
  AppStateBucket get currentState => _currentState;
  Stream<AppStateBucket> get onStateChanged => _stateController.stream;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    await _reconcileWithPreviousSession();
    await _emit(null, AppStateBucket.foreground);
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stateController.close();
  }

  Future<void> _reconcileWithPreviousSession() async {
    final row = await _db.readHeartbeat();
    if (row == null) return;
    final lastAlive = DateTime.fromMillisecondsSinceEpoch(row['timestamp'] as int, isUtc: true).toLocal();
    final lastState = AppStateBucket.values.byName(row['state'] as String);
    if (lastState == AppStateBucket.terminated) return;
    final now = DateTime.now();
    if (now.difference(lastAlive) < const Duration(seconds: 5)) return;
    await _repository.insertLifecycleEvent(LifecycleEvent(
      timestamp: lastAlive,
      fromState: lastState,
      toState: AppStateBucket.terminated,
    ));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _emit(_currentState, AppStateBucket.foreground);
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _emit(_currentState, AppStateBucket.background);
      case AppLifecycleState.detached:
        _emit(_currentState, AppStateBucket.terminated);
    }
  }

  Future<void> _emit(AppStateBucket? from, AppStateBucket to) async {
    if (from == to) return;
    final now = DateTime.now();
    _currentState = to;
    _stateController.add(to);
    await _repository.insertLifecycleEvent(LifecycleEvent(timestamp: now, fromState: from, toState: to));
    await _db.writeHeartbeat(now, to.name);
  }

  /// Call periodically (from the metric sampler's own timer tick) so the
  /// persisted heartbeat stays fresh even when no lifecycle callback fires.
  Future<void> heartbeat() => _db.writeHeartbeat(DateTime.now(), _currentState.name);
}
