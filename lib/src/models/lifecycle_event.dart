import 'app_lifecycle_state_bucket.dart';

/// A single transition between app states, e.g. background -> foreground.
class LifecycleEvent {
  LifecycleEvent({
    this.id,
    required this.timestamp,
    required this.fromState,
    required this.toState,
  });

  final int? id;
  final DateTime timestamp;
  final AppStateBucket? fromState;
  final AppStateBucket toState;

  Map<String, Object?> toMap() => {
        'id': id,
        'timestamp': timestamp.toUtc().millisecondsSinceEpoch,
        'fromState': fromState?.name,
        'toState': toState.name,
      };

  factory LifecycleEvent.fromMap(Map<String, Object?> map) => LifecycleEvent(
        id: map['id'] as int?,
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int, isUtc: true).toLocal(),
        fromState: map['fromState'] == null ? null : AppStateBucket.values.byName(map['fromState'] as String),
        toState: AppStateBucket.values.byName(map['toState'] as String),
      );
}
