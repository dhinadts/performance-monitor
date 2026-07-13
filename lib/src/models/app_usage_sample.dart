/// One persisted per-app usage snapshot: how much foreground time a given
/// package accumulated over [periodStart, periodEnd), as recorded by
/// Android's UsageStatsManager and captured at [capturedAt]. This is the
/// storage-shaped counterpart of [NativeAppUsageStat] — the controller adds
/// the period/capture bookkeeping before persisting each native reading.
class AppUsageSample {
  AppUsageSample({
    this.id,
    required this.packageName,
    required this.totalForegroundMs,
    required this.lastTimeUsed,
    required this.periodStart,
    required this.periodEnd,
    required this.capturedAt,
  });

  final int? id;
  final String packageName;
  final int totalForegroundMs;
  final DateTime lastTimeUsed;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime capturedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'packageName': packageName,
        'totalForegroundMs': totalForegroundMs,
        'lastTimeUsed': lastTimeUsed.toUtc().millisecondsSinceEpoch,
        'periodStart': periodStart.toUtc().millisecondsSinceEpoch,
        'periodEnd': periodEnd.toUtc().millisecondsSinceEpoch,
        'capturedAt': capturedAt.toUtc().millisecondsSinceEpoch,
      };

  factory AppUsageSample.fromMap(Map<String, Object?> map) => AppUsageSample(
        id: map['id'] as int?,
        packageName: map['packageName'] as String,
        totalForegroundMs: map['totalForegroundMs'] as int,
        lastTimeUsed: DateTime.fromMillisecondsSinceEpoch(map['lastTimeUsed'] as int, isUtc: true).toLocal(),
        periodStart: DateTime.fromMillisecondsSinceEpoch(map['periodStart'] as int, isUtc: true).toLocal(),
        periodEnd: DateTime.fromMillisecondsSinceEpoch(map['periodEnd'] as int, isUtc: true).toLocal(),
        capturedAt: DateTime.fromMillisecondsSinceEpoch(map['capturedAt'] as int, isUtc: true).toLocal(),
      );
}
