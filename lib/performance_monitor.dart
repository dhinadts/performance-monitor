/// Self-instrumentation performance SDK: CPU, memory, battery, UI jank, and
/// API-call metrics for the app you embed it in, bucketed by
/// foreground/background/terminated state and rollable up to
/// hourly/daily/weekly/monthly aggregates.
///
/// This SDK can only observe the app it is embedded in — no third-party app,
/// sandboxed mobile OS gives no API for measuring another app's CPU,
/// battery, or rendering from outside it.
library;

export 'src/collectors/http_collector.dart' show TrackedHttpClient;
export 'src/models/aggregate_report.dart' show AggregateReport, AggregationPeriod;
export 'src/models/api_call_record.dart' show ApiCallRecord;
export 'src/models/app_lifecycle_state_bucket.dart' show AppStateBucket, AppStateBucketLabel;
export 'src/models/installed_app_info.dart' show InstalledAppInfo;
export 'src/models/jank_sample.dart' show JankSample;
export 'src/models/lifecycle_event.dart' show LifecycleEvent;
export 'src/models/metric_sample.dart' show MetricSample;
export 'src/performance_monitor_controller.dart' show PerformanceMonitor;
export 'src/storage/metrics_repository.dart' show MetricsRepository;
