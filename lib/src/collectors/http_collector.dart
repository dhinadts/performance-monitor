import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/api_call_record.dart';
import '../storage/metrics_repository.dart';
import 'lifecycle_tracker.dart';

/// Drop-in [http.Client] that times every request/response and persists it
/// as an [ApiCallRecord]. Use it anywhere you'd otherwise construct
/// `http.Client()`, or pass it to packages that accept a custom client.
///
/// ```dart
/// final client = TrackedHttpClient(repository: monitor.repository, lifecycleTracker: monitor.lifecycleTracker);
/// final response = await client.get(Uri.parse('https://api.example.com/data'));
/// ```
class TrackedHttpClient extends http.BaseClient {
  TrackedHttpClient({
    required this.repository,
    required this.lifecycleTracker,
    http.Client? inner,
  }) : _inner = inner ?? http.Client();

  final MetricsRepository repository;
  final LifecycleTracker lifecycleTracker;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final stopwatch = Stopwatch()..start();
    final requestBytes = request is http.Request ? request.bodyBytes.length : 0;
    try {
      final response = await _inner.send(request);
      stopwatch.stop();
      final responseBytes = response.contentLength ?? 0;
      unawaited(_record(
        request: request,
        statusCode: response.statusCode,
        durationMs: stopwatch.elapsedMilliseconds,
        requestBytes: requestBytes,
        responseBytes: responseBytes,
        error: null,
      ));
      return response;
    } catch (e) {
      stopwatch.stop();
      unawaited(_record(
        request: request,
        statusCode: -1,
        durationMs: stopwatch.elapsedMilliseconds,
        requestBytes: requestBytes,
        responseBytes: 0,
        error: e.toString(),
      ));
      rethrow;
    }
  }

  Future<void> _record({
    required http.BaseRequest request,
    required int statusCode,
    required int durationMs,
    required int requestBytes,
    required int responseBytes,
    required String? error,
  }) {
    return repository.insertApiCall(ApiCallRecord(
      timestamp: DateTime.now(),
      state: lifecycleTracker.currentState,
      method: request.method,
      url: request.url.toString(),
      statusCode: statusCode,
      durationMs: durationMs,
      requestBytes: requestBytes,
      responseBytes: responseBytes,
      error: error,
    ));
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
