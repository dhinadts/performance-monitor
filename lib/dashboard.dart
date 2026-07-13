/// Optional dashboard UI, kept as a separate entrypoint from
/// `performance_monitor.dart` so apps that only want the collectors (no
/// fl_chart dependency pulled into their widget tree) can skip this import.
library;

export 'src/dashboard/performance_dashboard_screen.dart' show PerformanceDashboardScreen;
