import Flutter
import UIKit

/// Reads CPU/memory/battery figures for THIS process only, from public APIs:
///  - getrusage(RUSAGE_SELF) for user+system CPU time consumed by this process
///  - mach_task_basic_info for this process's resident memory footprint
///  - UIDevice.current.batteryLevel/batteryState for the device-wide battery
///
/// iOS gives sandboxed apps no way to read these figures for other apps.
public class PerformanceMonitorPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "performance_monitor", binaryMessenger: registrar.messenger())
    let instance = PerformanceMonitorPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getPlatformVersion":
      result("iOS " + UIDevice.current.systemVersion)
    case "getCpuSample":
      result(readCpuSample())
    case "getMemorySample":
      result(readMemorySample())
    case "getBatterySample":
      result(readBatterySample())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func readCpuSample() -> [String: Any] {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    let userMicros = Int64(usage.ru_utime.tv_sec) * 1_000_000 + Int64(usage.ru_utime.tv_usec)
    let sysMicros = Int64(usage.ru_stime.tv_sec) * 1_000_000 + Int64(usage.ru_stime.tv_usec)
    let elapsedMillis = Int64(ProcessInfo.processInfo.systemUptime * 1000)
    return [
      "processCpuTimeMicros": userMicros + sysMicros,
      "elapsedRealtimeMillis": elapsedMillis,
      "coreCount": ProcessInfo.processInfo.activeProcessorCount,
    ]
  }

  private func readMemorySample() -> [String: Any] {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
    let result: kern_return_t = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
      }
    }
    let residentKb = result == KERN_SUCCESS ? Int64(info.resident_size / 1024) : 0
    return ["residentKb": residentKb]
  }

  private func readBatterySample() -> [String: Any] {
    let device = UIDevice.current
    device.isBatteryMonitoringEnabled = true
    let level = device.batteryLevel
    let percent = level < 0 ? -1 : Int(level * 100)
    let isCharging = device.batteryState == .charging || device.batteryState == .full
    return ["levelPercent": percent, "isCharging": isCharging]
  }
}
