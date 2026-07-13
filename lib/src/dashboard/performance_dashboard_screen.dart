import 'dashboard_data.dart';
import 'widgets/summary_cards.dart';
import 'package:flutter/material.dart';
import '../models/api_call_record.dart';
import '../models/aggregate_report.dart';
import '../models/app_usage_sample.dart';
import 'widgets/app_usage_chart.dart';
import 'widgets/metric_trend_chart.dart';
import '../models/installed_app_info.dart';
import 'widgets/recent_api_calls_list.dart';
import 'widgets/state_breakdown_chart.dart';
import '../performance_monitor_controller.dart';
import '../models/app_lifecycle_state_bucket.dart';


/// Drop-in screen that visualizes everything [PerformanceMonitor] has
/// collected: per-state summary cards, a foreground metric trend chart,
/// a foreground/background/terminated time breakdown, and recent API calls.
///
/// ```dart
/// Navigator.push(context, MaterialPageRoute(
///   builder: (_) => PerformanceDashboardScreen(monitor: PerformanceMonitor.instance),
/// ));
/// ```
class PerformanceDashboardScreen extends StatefulWidget {
  const PerformanceDashboardScreen({super.key, required this.monitor});

  final PerformanceMonitor monitor;

  @override
  State<PerformanceDashboardScreen> createState() => _PerformanceDashboardScreenState();
}

class _PerformanceDashboardScreenState extends State<PerformanceDashboardScreen> {
  AggregationPeriod _period = AggregationPeriod.hourly;
  AppStateBucket _selectedState = AppStateBucket.foreground;
  InstalledAppInfo? _selectedApp;
  List<InstalledAppInfo> _apps = const [];
  bool _hasUsageAccess = false;
  Map<String, AppUsageSample> _usageByPackage = const {};

  late Future<_DashboardSnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DashboardSnapshot> _load() async {
    // System apps (Android system UI, carrier services, etc.) aren't useful
    // dev-tool targets and there are dozens of them — only user-installed
    // apps (this app included) show up in the selector.
    final rawApps = await widget.monitor.getInstalledApps();
    final apps = rawApps.where((app) => !app.isSystemApp).toList();

    final hasUsageAccess = await widget.monitor.hasUsageAccessPermission();
    final usageSnapshot = hasUsageAccess ? await widget.monitor.refreshAppUsage() : const <AppUsageSample>[];

    final reports = await loadDashboardReports(widget.monitor, _period);
    final now = DateTime.now();
    final calls = await widget.monitor.repository.queryApiCalls(
      from: rangeStartFor(_period, now),
      to: now,
      limit: 20,
    );
    final totalsByState = {
      for (final state in AppStateBucket.values) state: StateTotals.from(state, reports),
    };

    final resolvedApp = (_selectedApp != null && apps.any((app) => app.packageName == _selectedApp!.packageName))
        ? _selectedApp
        : (apps.isNotEmpty ? apps.first : null);

    final usageHistory = (hasUsageAccess && resolvedApp != null)
        ? await widget.monitor.getAppUsageHistory(
            packageName: resolvedApp.packageName,
            from: now.subtract(const Duration(days: 7)),
            to: now,
          )
        : const <AppUsageSample>[];

    final snapshot = _DashboardSnapshot(
      reports: reports,
      calls: calls,
      totalsByState: totalsByState,
      usageHistory: usageHistory,
    );
    if (!mounted) return snapshot;
    setState(() {
      _apps = apps;
      _selectedApp = resolvedApp;
      _hasUsageAccess = hasUsageAccess;
      _usageByPackage = {for (final sample in usageSnapshot) sample.packageName: sample};
    });
    return snapshot;
  }

  void _refresh() => setState(() => _future = _load());

  void _onAppSelected(InstalledAppInfo? app) {
    setState(() => _selectedApp = app);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('App Performance'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<_DashboardSnapshot>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _buildAppSelector(),
                const SizedBox(height: 12),
                _buildPeriodSelector(),
                const SizedBox(height: 12),
                _buildStateSelector(),
                const SizedBox(height: 12),
                _buildAppStatusCard(),
                const SizedBox(height: 12),
                if (!_hasUsageAccess) ...[
                  _buildUsageAccessBanner(),
                  const SizedBox(height: 12),
                ],
                _buildUsagePerformanceCard(data),
                const SizedBox(height: 12),
                SummaryCards(totals: data.totalsByState[_selectedState]! ),
                const SizedBox(height: 12),
                MetricTrendChart(reports: data.reports, period: _period),
                const SizedBox(height: 12),
                StateBreakdownChart(totalsByState: data.totalsByState),
                const SizedBox(height: 12),
                RecentApiCallsList(calls: data.calls),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Select app', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            DropdownButtonFormField<InstalledAppInfo>(
              value: _selectedApp,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Choose an app'),
              items: _apps
                  .map(
                    (app) => DropdownMenuItem<InstalledAppInfo>(
                      value: app,
                      child: Text('${app.appName} (${app.packageName})'),
                    ),
                  )
                  .toList(),
              onChanged: _onAppSelected,
            ),
            const SizedBox(height: 4),
            Text(
              'System apps are hidden — only user-installed apps are shown.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppStatusCard() {
    final app = _selectedApp;
    if (app == null) {
      return const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No installed apps available.')));
    }

    final status = app.isEnabled ? 'Enabled' : 'Disabled';
    final performanceHint = app.isSystemApp ? 'System app' : 'User app';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(app.appName, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(app.packageName, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pill(status, app.isEnabled ? Colors.green : Colors.orange),
                _pill(performanceHint, Colors.blue),
                _pill('v${app.versionName ?? app.versionCode}', Colors.indigo),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Selected app status and performance are shown below using the currently collected metrics for this session.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsageAccessBanner() {
    return Card(
      color: Colors.amber.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Usage access not granted', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(
              'Real CPU/memory can only be read for this app itself — the OS blocks that for '
              'other apps without root. Grant "Usage access" so per-app foreground time and '
              'last-used data (the closest available performance proxy for other apps) can be '
              'measured and stored below.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await widget.monitor.requestUsageAccessPermission();
              },
              child: const Text('Grant usage access'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsagePerformanceCard(_DashboardSnapshot data) {
    final app = _selectedApp;
    if (app == null) return const SizedBox.shrink();

    final latest = _usageByPackage[app.packageName];
    final isSelf = app.isCurrentApp;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Usage & performance', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              isSelf
                  ? 'Real CPU/memory for this app is measured directly and shown in the charts below.'
                  : 'Real CPU/memory is unreachable for other apps without root. Foreground time and '
                      'last-used are Android\'s own UsageStatsManager figures, captured every time you '
                      'open or refresh this screen and stored in SQLite.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (!_hasUsageAccess)
              const Text('Grant usage access above to see data here.')
            else if (latest == null)
              const Text('No usage recorded for this app in the last 24 hours.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _pill('${(latest.totalForegroundMs / 60000).toStringAsFixed(1)} min / 24h', Colors.teal),
                  _pill('Last used ${_formatRelative(latest.lastTimeUsed)}', Colors.purple),
                ],
              ),
            if (_hasUsageAccess) ...[
              const SizedBox(height: 12),
              AppUsageChart(samples: data.usageHistory),
            ],
          ],
        ),
      ),
    );
  }

  String _formatRelative(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _buildPeriodSelector() {
    return SegmentedButton<AggregationPeriod>(
      segments: const [
        ButtonSegment(value: AggregationPeriod.hourly, label: Text('Hour')),
        ButtonSegment(value: AggregationPeriod.daily, label: Text('Day')),
        ButtonSegment(value: AggregationPeriod.weekly, label: Text('Week')),
        ButtonSegment(value: AggregationPeriod.monthly, label: Text('Month')),
      ],
      selected: {_period},
      onSelectionChanged: (selection) {
        setState(() => _period = selection.first);
        _refresh();
      },
    );
  }

  Widget _buildStateSelector() {
    return SegmentedButton<AppStateBucket>(
      segments: [
        for (final state in AppStateBucket.values) ButtonSegment(value: state, label: Text(state.label)),
      ],
      selected: {_selectedState},
      onSelectionChanged: (selection) => setState(() => _selectedState = selection.first),
    );
  }
}

class _DashboardSnapshot {
  _DashboardSnapshot({
    required this.reports,
    required this.calls,
    required this.totalsByState,
    required this.usageHistory,
  });
  final List<AggregateReport> reports;
  final List<ApiCallRecord> calls;
  final Map<AppStateBucket, StateTotals> totalsByState;
  final List<AppUsageSample> usageHistory;
}
