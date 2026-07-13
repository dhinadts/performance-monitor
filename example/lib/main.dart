import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:performance_monitor/dashboard.dart';
import 'package:performance_monitor/performance_monitor.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final monitor = PerformanceMonitor.instance;
  await monitor.init(sampleInterval: const Duration(seconds: 5));
  monitor.start();
  runApp(MyApp(monitor: monitor));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.monitor});

  final PerformanceMonitor monitor;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Performance Monitor Demo',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: HomeScreen(monitor: monitor),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.monitor});

  final PerformanceMonitor monitor;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TrackedHttpClient _httpClient;
  String _status = 'Idle';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _httpClient = widget.monitor.createHttpClient();
  }

  @override
  void dispose() {
    _httpClient.close();
    super.dispose();
  }

  Future<void> _makeSuccessfulCall() async {
    setState(() {
      _busy = true;
      _status = 'Calling API...';
    });
    try {
      final response = await _httpClient.get(Uri.parse('https://jsonplaceholder.typicode.com/todos/1'));
      final body = jsonDecode(response.body);
      setState(() => _status = 'OK ${response.statusCode}: $body');
    } catch (e) {
      setState(() => _status = 'Call failed: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _makeFailingCall() async {
    setState(() {
      _busy = true;
      _status = 'Calling API (expect 404)...';
    });
    try {
      final response = await _httpClient.get(Uri.parse('https://jsonplaceholder.typicode.com/does-not-exist'));
      setState(() => _status = 'Response ${response.statusCode}');
    } catch (e) {
      setState(() => _status = 'Call failed: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  /// Deliberately blocks the UI isolate for ~1.5s with CPU-bound work, to
  /// produce a visible CPU spike and dropped/janky frames in the dashboard.
  Future<void> _simulateCpuLoad() async {
    setState(() {
      _busy = true;
      _status = 'Burning CPU...';
    });
    await Future<void>.delayed(Duration.zero);
    final random = Random();
    final stopwatch = Stopwatch()..start();
    double acc = 0;
    while (stopwatch.elapsedMilliseconds < 1500) {
      acc += sqrt(random.nextDouble() * 1e9);
    }
    setState(() {
      _busy = false;
      _status = 'CPU burn done (checksum ${acc.toStringAsFixed(0)})';
    });
  }

  Future<void> _clearData() async {
    await widget.monitor.clearAll();
    setState(() => _status = 'Cleared all collected data');
  }

  void _openDashboard() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PerformanceDashboardScreen(monitor: widget.monitor)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Performance Monitor Demo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_status, style: Theme.of(context).textTheme.bodyMedium),
              ),
            ),
            const SizedBox(height: 16),
            Text('Generate activity', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _makeSuccessfulCall,
              icon: const Icon(Icons.cloud_done_outlined),
              label: const Text('Make a successful API call'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _makeFailingCall,
              icon: const Icon(Icons.error_outline),
              label: const Text('Make a failing API call'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _simulateCpuLoad,
              icon: const Icon(Icons.local_fire_department_outlined),
              label: const Text('Simulate CPU load (1.5s)'),
            ),
            const SizedBox(height: 24),
            Text('Try this: press Home to background the app for a bit, or '
                'swipe it away, then reopen — the dashboard\'s state '
                'breakdown will reflect it.', style: Theme.of(context).textTheme.bodySmall),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: _clearData,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Clear collected data'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _openDashboard,
              icon: const Icon(Icons.dashboard_outlined),
              label: const Text('Open performance dashboard'),
            ),
          ],
        ),
      ),
    );
  }
}
