package com.ipkwealth.performance.performance_monitor

import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Debug
import android.os.Process
import android.os.SystemClock
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.io.RandomAccessFile

/**
 * Reads CPU/memory/battery figures for THIS process only, from public,
 * no-permission-required sources:
 *  - /proc/self/stat (utime+stime jiffies) for CPU time consumed by this process
 *  - Debug.getMemoryInfo() (PSS) for this process's memory footprint
 *  - BatteryManager for the device-wide battery level/charging state
 *
 * There is no supported way for a sandboxed app to read these figures for
 * OTHER installed apps without root/system privileges.
 */
class PerformanceMonitorPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var appContext: Context

    private val clockTicksPerSecond: Long = jiffiesPerSecond()

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        appContext = flutterPluginBinding.applicationContext
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "performance_monitor")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getPlatformVersion" -> result.success("Android ${android.os.Build.VERSION.RELEASE}")
            "getCpuSample" -> result.success(readCpuSample())
            "getMemorySample" -> result.success(readMemorySample())
            "getBatterySample" -> result.success(readBatterySample())
            "getInstalledApps" -> result.success(readInstalledApps())
            "hasUsageAccess" -> result.success(hasUsageAccess())
            "requestUsageAccess" -> {
                requestUsageAccess()
                result.success(null)
            }
            "getAppUsageStats" -> {
                val startTime = (call.argument<Number>("startTimeMs"))?.toLong() ?: 0L
                val endTime = (call.argument<Number>("endTimeMs"))?.toLong() ?: System.currentTimeMillis()
                result.success(readAppUsageStats(startTime, endTime))
            }
            else -> result.notImplemented()
        }
    }

    private fun readCpuSample(): Map<String, Any> {
        val (utime, stime) = readSelfStatTicks()
        val processCpuTimeMicros = ((utime + stime) * 1_000_000L) / clockTicksPerSecond
        return mapOf(
            "processCpuTimeMicros" to processCpuTimeMicros,
            "elapsedRealtimeMillis" to SystemClock.elapsedRealtime(),
            "coreCount" to Runtime.getRuntime().availableProcessors(),
        )
    }

    /** Returns (utime, stime) in clock ticks from /proc/self/stat fields 14 and 15. */
    private fun readSelfStatTicks(): Pair<Long, Long> {
        return try {
            RandomAccessFile("/proc/self/stat", "r").use { file ->
                val line = file.readLine()
                // Field 2 (comm) may contain spaces inside parentheses; split after the ')'.
                val afterComm = line.substringAfter(") ")
                val fields = afterComm.split(" ")
                // fields[0] is field 3 (state); utime is field 14 -> index 11, stime field 15 -> index 12
                val utime = fields[11].toLongOrNull() ?: 0L
                val stime = fields[12].toLongOrNull() ?: 0L
                Pair(utime, stime)
            }
        } catch (e: Exception) {
            Pair(0L, 0L)
        }
    }

    private fun readMemorySample(): Map<String, Any> {
        val info = Debug.MemoryInfo()
        Debug.getMemoryInfo(info)
        return mapOf("residentKb" to info.totalPss)
    }

    private fun readBatterySample(): Map<String, Any> {
        val filter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        val batteryStatus = appContext.registerReceiver(null, filter)
        val level = batteryStatus?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = batteryStatus?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
        val status = batteryStatus?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val percent = if (level >= 0 && scale > 0) (level * 100) / scale else -1
        val isCharging =
            status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
        return mapOf("levelPercent" to percent, "isCharging" to isCharging)
    }

    private fun readInstalledApps(): List<Map<String, Any?>> {
        return appContext.packageManager.getInstalledApplications(PackageManager.GET_META_DATA)
            .sortedBy { it.loadLabel(appContext.packageManager).toString().lowercase() }
            .map { appInfo ->
                val packageName = appInfo.packageName
                val packageInfo = appContext.packageManager.getPackageInfo(packageName, PackageManager.GET_META_DATA)
                mapOf(
                    "packageName" to packageName,
                    "appName" to appInfo.loadLabel(appContext.packageManager).toString(),
                    "versionName" to packageInfo.versionName,
                    "versionCode" to packageInfo.longVersionCode.toInt(),
                    "isEnabled" to (appContext.packageManager.getApplicationEnabledSetting(packageName) != PackageManager.COMPONENT_ENABLED_STATE_DISABLED),
                    "isSystemApp" to ((appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                    "isCurrentApp" to (packageName == appContext.packageName),
                )
            }
    }

    /**
     * PACKAGE_USAGE_STATS is a "protected" permission: declaring it in the
     * manifest is not enough and it cannot be requested via the normal
     * runtime-permission dialog. The user must flip it on manually via
     * Settings > Apps > Special access > Usage access (opened by
     * [requestUsageAccess]) — this just checks whether they already have.
     */
    private fun hasUsageAccess(): Boolean {
        val appOps = appContext.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    appContext.packageName,
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    appContext.packageName,
                )
            }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun requestUsageAccess() {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        appContext.startActivity(intent)
    }

    /**
     * Real per-app CPU/memory is not obtainable for other apps without root —
     * Android's sandbox blocks it outright. UsageStatsManager is the closest
     * legitimate substitute: real, OS-recorded foreground time and last-used
     * timestamps per package, aggregated over [startTime, endTime). Returns
     * an empty list (not an error) when usage access hasn't been granted, so
     * callers can fall back to install-metadata-only display.
     */
    private fun readAppUsageStats(startTime: Long, endTime: Long): List<Map<String, Any?>> {
        if (!hasUsageAccess()) return emptyList()
        val usageStatsManager = appContext.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val stats = usageStatsManager.queryUsageStats(UsageStatsManager.INTERVAL_BEST, startTime, endTime)
            ?: return emptyList()
        return stats
            .filter { it.totalTimeInForeground > 0 }
            .map { stat ->
                mapOf(
                    "packageName" to stat.packageName,
                    "totalForegroundMs" to stat.totalTimeInForeground,
                    "lastTimeUsed" to stat.lastTimeUsed,
                )
            }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {}
    override fun onDetachedFromActivityForConfigChanges() {}
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {}
    override fun onDetachedFromActivity() {}

    companion object {
        private fun jiffiesPerSecond(): Long {
            return try {
                // Almost universally 100 on Android (CLK_TCK / USER_HZ).
                100L
            } catch (e: Exception) {
                100L
            }
        }
    }
}
