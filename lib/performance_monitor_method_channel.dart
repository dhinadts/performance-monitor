import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'src/models/installed_app_info.dart';
import 'performance_monitor_platform_interface.dart';

/// An implementation of [PerformanceMonitorPlatform] that uses method channels.
class MethodChannelPerformanceMonitor extends PerformanceMonitorPlatform {
  @visibleForTesting
  final methodChannel = const MethodChannel('performance_monitor');

  @override
  Future<String?> getPlatformVersion() async {
    return methodChannel.invokeMethod<String>('getPlatformVersion');
  }

  @override
  Future<NativeCpuSample> getCpuSample() async {
    final result = await methodChannel.invokeMethod<Map<dynamic, dynamic>>('getCpuSample');
    return NativeCpuSample.fromMap(result!);
  }

  @override
  Future<NativeMemorySample> getMemorySample() async {
    final result = await methodChannel.invokeMethod<Map<dynamic, dynamic>>('getMemorySample');
    return NativeMemorySample.fromMap(result!);
  }

  @override
  Future<NativeBatterySample> getBatterySample() async {
    final result = await methodChannel.invokeMethod<Map<dynamic, dynamic>>('getBatterySample');
    return NativeBatterySample.fromMap(result!);
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() async {
    final result = await methodChannel.invokeMethod<List<dynamic>>('getInstalledApps');
    final apps = result ?? const <dynamic>[];
    return apps.map((item) => InstalledAppInfo.fromMap(Map<String, dynamic>.from(item as Map))).toList();
  }

  @override
  Future<bool> hasUsageAccess() async {
    final result = await methodChannel.invokeMethod<bool>('hasUsageAccess');
    return result ?? false;
  }

  @override
  Future<void> requestUsageAccess() {
    return methodChannel.invokeMethod('requestUsageAccess');
  }

  @override
  Future<List<NativeAppUsageStat>> getAppUsageStats({required DateTime from, required DateTime to}) async {
    final result = await methodChannel.invokeMethod<List<dynamic>>('getAppUsageStats', {
      'startTimeMs': from.millisecondsSinceEpoch,
      'endTimeMs': to.millisecondsSinceEpoch,
    });
    final stats = result ?? const <dynamic>[];
    return stats
        .map((item) => NativeAppUsageStat.fromMap(Map<String, dynamic>.from(item as Map)))
        .toList();
  }
}
