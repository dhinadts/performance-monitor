import 'package:flutter_test/flutter_test.dart';
import 'package:performance_monitor/performance_monitor.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:performance_monitor/performance_monitor_method_channel.dart';
import 'package:performance_monitor/performance_monitor_platform_interface.dart';

class MockPerformanceMonitorPlatform with MockPlatformInterfaceMixin implements PerformanceMonitorPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');

  @override
  Future<NativeCpuSample> getCpuSample() => Future.value(
        NativeCpuSample(processCpuTimeMicros: 0, elapsedRealtimeMillis: 0, coreCount: 4),
      );

  @override
  Future<NativeMemorySample> getMemorySample() => Future.value(NativeMemorySample(residentKb: 0));

  @override
  Future<NativeBatterySample> getBatterySample() =>
      Future.value(NativeBatterySample(levelPercent: 100, isCharging: false));

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() => Future.value([
        InstalledAppInfo(
          packageName: 'com.example.demo',
          appName: 'Demo app',
          versionName: '1.2.3',
          versionCode: 123,
          isEnabled: true,
          isSystemApp: false,
          isCurrentApp: true,
        ),
      ]);

  @override
  Future<bool> hasUsageAccess() => Future.value(false);

  @override
  Future<void> requestUsageAccess() => Future.value();

  @override
  Future<List<NativeAppUsageStat>> getAppUsageStats({required DateTime from, required DateTime to}) =>
      Future.value(const []);
}

void main() {
  final PerformanceMonitorPlatform initialPlatform = PerformanceMonitorPlatform.instance;

  test('$MethodChannelPerformanceMonitor is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelPerformanceMonitor>());
  });

  test('getPlatformVersion', () async {
    final fakePlatform = MockPerformanceMonitorPlatform();
    PerformanceMonitorPlatform.instance = fakePlatform;

    expect(await PerformanceMonitorPlatform.instance.getPlatformVersion(), '42');
  });

  test('getInstalledApps delegates through the monitor', () async {
    final fakePlatform = MockPerformanceMonitorPlatform();
    PerformanceMonitorPlatform.instance = fakePlatform;

    final apps = await PerformanceMonitor.instance.getInstalledApps();

    expect(apps, hasLength(1));
    expect(apps.first.packageName, 'com.example.demo');
    expect(apps.first.appName, 'Demo app');
  });
}
