import 'src/models/installed_app_info.dart';
import 'performance_monitor_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';


/// Raw CPU-time sample for the current process, read straight from the OS.
///
/// Two samples taken apart in time let the collector compute a CPU% delta;
/// a single sample is meaningless on its own.
class NativeCpuSample {
  NativeCpuSample({
    required this.processCpuTimeMicros,
    required this.elapsedRealtimeMillis,
    required this.coreCount,
  });

  /// Cumulative user+system CPU time consumed by this process, in microseconds.
  final int processCpuTimeMicros;

  /// Monotonic device uptime at the moment of sampling, in milliseconds.
  final int elapsedRealtimeMillis;

  /// Number of logical CPU cores available to the device.
  final int coreCount;

  factory NativeCpuSample.fromMap(Map<dynamic, dynamic> map) {
    return NativeCpuSample(
      processCpuTimeMicros: (map['processCpuTimeMicros'] as num).toInt(),
      elapsedRealtimeMillis: (map['elapsedRealtimeMillis'] as num).toInt(),
      coreCount: (map['coreCount'] as num).toInt(),
    );
  }
}

class NativeMemorySample {
  NativeMemorySample({required this.residentKb});

  /// Resident/PSS memory used by this process, in kilobytes.
  final int residentKb;

  factory NativeMemorySample.fromMap(Map<dynamic, dynamic> map) {
    return NativeMemorySample(residentKb: (map['residentKb'] as num).toInt());
  }
}

class NativeBatterySample {
  NativeBatterySample({
    required this.levelPercent,
    required this.isCharging,
  });

  /// Battery level, 0-100. -1 if unavailable.
  final int levelPercent;
  final bool isCharging;

  factory NativeBatterySample.fromMap(Map<dynamic, dynamic> map) {
    return NativeBatterySample(
      levelPercent: (map['levelPercent'] as num).toInt(),
      isCharging: map['isCharging'] as bool,
    );
  }
}

/// Raw per-app usage figures for one package over the queried window, read
/// from Android's UsageStatsManager — the closest OS-legitimate substitute
/// for per-app CPU/memory, which sandboxed apps cannot read for other apps
/// without root. Requires the user to have granted Usage Access; see
/// [PerformanceMonitorPlatform.hasUsageAccess].
class NativeAppUsageStat {
  NativeAppUsageStat({
    required this.packageName,
    required this.totalForegroundMs,
    required this.lastTimeUsed,
  });

  final String packageName;
  final int totalForegroundMs;
  final DateTime lastTimeUsed;

  factory NativeAppUsageStat.fromMap(Map<dynamic, dynamic> map) {
    return NativeAppUsageStat(
      packageName: map['packageName'] as String,
      totalForegroundMs: (map['totalForegroundMs'] as num).toInt(),
      lastTimeUsed: DateTime.fromMillisecondsSinceEpoch((map['lastTimeUsed'] as num).toInt()),
    );
  }
}

abstract class PerformanceMonitorPlatform extends PlatformInterface {
  PerformanceMonitorPlatform() : super(token: _token);

  static final Object _token = Object();

  static PerformanceMonitorPlatform _instance = MethodChannelPerformanceMonitor();

  static PerformanceMonitorPlatform get instance => _instance;

  static set instance(PerformanceMonitorPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('getPlatformVersion() has not been implemented.');
  }

  Future<NativeCpuSample> getCpuSample() {
    throw UnimplementedError('getCpuSample() has not been implemented.');
  }

  Future<NativeMemorySample> getMemorySample() {
    throw UnimplementedError('getMemorySample() has not been implemented.');
  }

  Future<NativeBatterySample> getBatterySample() {
    throw UnimplementedError('getBatterySample() has not been implemented.');
  }

  Future<List<InstalledAppInfo>> getInstalledApps() {
    throw UnimplementedError('getInstalledApps() has not been implemented.');
  }

  /// Whether the user has granted this app "Usage access" (Settings > Apps >
  /// Special access > Usage access) — required for [getAppUsageStats].
  Future<bool> hasUsageAccess() {
    throw UnimplementedError('hasUsageAccess() has not been implemented.');
  }

  /// Opens the system "Usage access" settings screen so the user can grant
  /// it manually — this permission cannot be requested via a runtime dialog.
  Future<void> requestUsageAccess() {
    throw UnimplementedError('requestUsageAccess() has not been implemented.');
  }

  /// Per-app foreground-time usage over [from, to), for every app the OS has
  /// recorded usage for in that window. Returns an empty list (not an error)
  /// when usage access hasn't been granted.
  Future<List<NativeAppUsageStat>> getAppUsageStats({required DateTime from, required DateTime to}) {
    throw UnimplementedError('getAppUsageStats() has not been implemented.');
  }
}
