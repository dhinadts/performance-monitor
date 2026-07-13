import 'app_lifecycle_state_bucket.dart';

/// One outbound HTTP call made through [TrackedHttpClient].
class ApiCallRecord {
  ApiCallRecord({
    this.id,
    required this.timestamp,
    required this.state,
    required this.method,
    required this.url,
    required this.statusCode,
    required this.durationMs,
    required this.requestBytes,
    required this.responseBytes,
    this.error,
  });

  final int? id;
  final DateTime timestamp;
  final AppStateBucket state;
  final String method;
  final String url;

  /// -1 when the request failed before receiving a response.
  final int statusCode;
  final int durationMs;
  final int requestBytes;
  final int responseBytes;
  final String? error;

  bool get isError => error != null || statusCode >= 400 || statusCode < 0;

  Map<String, Object?> toMap() => {
        'id': id,
        'timestamp': timestamp.toUtc().millisecondsSinceEpoch,
        'state': state.name,
        'method': method,
        'url': url,
        'statusCode': statusCode,
        'durationMs': durationMs,
        'requestBytes': requestBytes,
        'responseBytes': responseBytes,
        'error': error,
      };

  factory ApiCallRecord.fromMap(Map<String, Object?> map) => ApiCallRecord(
        id: map['id'] as int?,
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int, isUtc: true).toLocal(),
        state: AppStateBucket.values.byName(map['state'] as String),
        method: map['method'] as String,
        url: map['url'] as String,
        statusCode: map['statusCode'] as int,
        durationMs: map['durationMs'] as int,
        requestBytes: map['requestBytes'] as int,
        responseBytes: map['responseBytes'] as int,
        error: map['error'] as String?,
      );
}
