// Integration tests run on a real device/emulator, so the native platform
// channel (CPU/memory/battery) is genuinely available here, unlike in the
// host-only widget test.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:performance_monitor/performance_monitor.dart';
import 'package:performance_monitor/performance_monitor_platform_interface.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native platform channel returns real samples', (WidgetTester tester) async {
    final platform = PerformanceMonitorPlatform.instance;

    final version = await platform.getPlatformVersion();
    expect(version?.isNotEmpty, true);

    final cpu = await platform.getCpuSample();
    expect(cpu.coreCount, greaterThan(0));

    final memory = await platform.getMemorySample();
    expect(memory.residentKb, greaterThan(0));

    final battery = await platform.getBatterySample();
    expect(battery.levelPercent, inInclusiveRange(-1, 100));
  });

  testWidgets('PerformanceMonitor collects a real sample end to end', (WidgetTester tester) async {
    final monitor = PerformanceMonitor.instance;
    if (!monitor.isInitialized) {
      await monitor.init(sampleInterval: const Duration(seconds: 1));
    }
    monitor.start();
    await tester.pump(const Duration(seconds: 2));
    monitor.stop();

    final now = DateTime.now();
    final samples = await monitor.repository.queryMetricSamples(
      from: now.subtract(const Duration(minutes: 1)),
      to: now,
    );
    expect(samples, isNotEmpty);
  });
}
