import 'storage/database.dart';
import 'models/aggregate_report.dart';
import 'models/installed_app_info.dart';
import 'package:http/http.dart' as http;
import 'collectors/http_collector.dart';
import 'collectors/jank_collector.dart';
import 'storage/metrics_repository.dart';
import 'collectors/lifecycle_tracker.dart';
import 'collectors/resource_collector.dart';
import '../performance_monitor_platform_interface.dart';


/// Single entry point for the SDK: wires storage, collectors, and the
/// aggregation query together, and exposes the handful of calls a host app
/// needs (`init`, `start`, `stop`, `createHttpClient`, `aggregate`).
class PerformanceMonitor {
  PerformanceMonitor._();

  static final PerformanceMonitor instance = PerformanceMonitor._();

  late final PerformanceDatabase _db;
  late final MetricsRepository repository;
  late final LifecycleTracker lifecycleTracker;
  late final ResourceCollector _resourceCollector;
  late final JankCollector _jankCollector;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Opens local storage, starts lifecycle tracking, and prepares collectors.
  /// Call once, early (e.g. in `main()` before `runApp`). Does not start
  /// sampling yet — call [start] once the app is otherwise ready.
  Future<void> init({Duration sampleInterval = const Duration(seconds: 10)}) async {
    if (_initialized) return;
    _db = await PerformanceDatabase.open();
    repository = MetricsRepository(_db);
    lifecycleTracker = LifecycleTracker(_db, repository);
    await lifecycleTracker.start();
    _resourceCollector = ResourceCollector(repository, lifecycleTracker, sampleInterval: sampleInterval);
    _jankCollector = JankCollector(repository);
    _initialized = true;
  }

  void start() {
    _requireInitialized();
    _resourceCollector.start();
    _jankCollector.start();
  }

  void stop() {
    _requireInitialized();
    _resourceCollector.stop();
    _jankCollector.stop();
  }

  /// Returns an [http.Client] drop-in replacement that records every request
  /// it makes. Pass your own [inner] client to wrap an existing configured
  /// client (auth headers, base URL, etc).
  TrackedHttpClient createHttpClient({http.Client? inner}) {
    _requireInitialized();
    return TrackedHttpClient(repository: repository, lifecycleTracker: lifecycleTracker, inner: inner);
  }

  Future<List<AggregateReport>> aggregate({
    required AggregationPeriod period,
    required DateTime from,
    required DateTime to,
  }) {
    _requireInitialized();
    return repository.aggregate(period: period, from: from, to: to);
  }

  Future<List<InstalledAppInfo>> getInstalledApps() {
    return PerformanceMonitorPlatform.instance.getInstalledApps();
  }

  /// Dev/test helper: wipes every collected sample.
  Future<void> clearAll() {
    _requireInitialized();
    return _db.clearAll();
  }

  void _requireInitialized() {
    if (!_initialized) {
      throw StateError('PerformanceMonitor.instance.init() must be awaited before use.');
    }
  }
}
