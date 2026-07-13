import 'dashboard_data.dart';
import 'widgets/summary_cards.dart';
import 'package:flutter/material.dart';
import '../models/api_call_record.dart';
import '../models/aggregate_report.dart';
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

  late Future<_DashboardSnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DashboardSnapshot> _load() async {
    final apps = await widget.monitor.getInstalledApps();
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
    if (!mounted) return _DashboardSnapshot(reports: reports, calls: calls, totalsByState: totalsByState);
    setState(() {
      _apps = apps;
      if (_selectedApp == null || !_apps.any((app) => app.packageName == _selectedApp!.packageName)) {
        _selectedApp = apps.isNotEmpty ? apps.first : null;
      }
    });
    return _DashboardSnapshot(reports: reports, calls: calls, totalsByState: totalsByState);
  }

  void _refresh() => setState(() => _future = _load());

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
              onChanged: (value) => setState(() => _selectedApp = value),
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
  _DashboardSnapshot({required this.reports, required this.calls, required this.totalsByState});
  final List<AggregateReport> reports;
  final List<ApiCallRecord> calls;
  final Map<AppStateBucket, StateTotals> totalsByState;
}
