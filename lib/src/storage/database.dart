import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens (and migrates) the on-device SQLite database used to persist every
/// raw sample. All aggregation is computed on read via SQL GROUP BY, so the
/// raw tables are the only source of truth.
class PerformanceDatabase {
  PerformanceDatabase._(this._db);

  final Database _db;
  Database get db => _db;

  static PerformanceDatabase? _instance;

  static Future<PerformanceDatabase> open({String fileName = 'performance_monitor.db'}) async {
    if (_instance != null) return _instance!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, fileName);
    final db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE metric_samples (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp INTEGER NOT NULL,
            state TEXT NOT NULL,
            cpuPercent REAL NOT NULL,
            memoryKb INTEGER NOT NULL,
            batteryPercent INTEGER NOT NULL,
            isCharging INTEGER NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_metric_samples_timestamp ON metric_samples(timestamp)');

        await db.execute('''
          CREATE TABLE api_call_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp INTEGER NOT NULL,
            state TEXT NOT NULL,
            method TEXT NOT NULL,
            url TEXT NOT NULL,
            statusCode INTEGER NOT NULL,
            durationMs INTEGER NOT NULL,
            requestBytes INTEGER NOT NULL,
            responseBytes INTEGER NOT NULL,
            error TEXT
          )
        ''');
        await db.execute('CREATE INDEX idx_api_call_records_timestamp ON api_call_records(timestamp)');

        await db.execute('''
          CREATE TABLE jank_samples (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp INTEGER NOT NULL,
            buildMicros INTEGER NOT NULL,
            rasterMicros INTEGER NOT NULL,
            totalMicros INTEGER NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_jank_samples_timestamp ON jank_samples(timestamp)');

        await db.execute('''
          CREATE TABLE lifecycle_events (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp INTEGER NOT NULL,
            fromState TEXT,
            toState TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_lifecycle_events_timestamp ON lifecycle_events(timestamp)');

        // Single-row table (id always 1) recording the last moment the
        // process was known to be alive and which state it was in. Read back
        // on the next cold start to infer a `terminated` span when the
        // process died without a clean lifecycle callback (e.g. swipe-kill,
        // OOM kill, force-stop all skip Flutter's lifecycle callbacks).
        await db.execute('''
          CREATE TABLE heartbeat (
            id INTEGER PRIMARY KEY,
            timestamp INTEGER NOT NULL,
            state TEXT NOT NULL
          )
        ''');

        await _createAppUsageSamplesTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createAppUsageSamplesTable(db);
        }
      },
    );
    _instance = PerformanceDatabase._(db);
    return _instance!;
  }

  /// Test/dev helper: wipes all collected data.
  Future<void> clearAll() async {
    final batch = _db.batch();
    batch.delete('metric_samples');
    batch.delete('api_call_records');
    batch.delete('jank_samples');
    batch.delete('lifecycle_events');
    batch.delete('heartbeat');
    batch.delete('app_usage_samples');
    await batch.commit(noResult: true);
  }

  Future<Map<String, Object?>?> readHeartbeat() async {
    final rows = await _db.query('heartbeat', where: 'id = 1', limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> writeHeartbeat(DateTime timestamp, String state) async {
    await _db.insert(
      'heartbeat',
      {'id': 1, 'timestamp': timestamp.toUtc().millisecondsSinceEpoch, 'state': state},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // IF NOT EXISTS: onCreate/onUpgrade can both end up calling this for the
  // same on-disk database — e.g. a hot restart drops the Dart-side _instance
  // cache while the native sqflite connection stays open, so the next
  // openDatabase() re-runs the open lifecycle against a database that may
  // already have this table. Without the guard that throws "table already
  // exists" and aborts PerformanceMonitor.init() before runApp() ever fires.
  static Future<void> _createAppUsageSamplesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_usage_samples (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        packageName TEXT NOT NULL,
        totalForegroundMs INTEGER NOT NULL,
        lastTimeUsed INTEGER NOT NULL,
        periodStart INTEGER NOT NULL,
        periodEnd INTEGER NOT NULL,
        capturedAt INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_app_usage_samples_package_captured ON app_usage_samples(packageName, capturedAt)',
    );
  }
}
