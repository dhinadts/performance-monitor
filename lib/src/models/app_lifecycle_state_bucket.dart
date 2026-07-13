/// The three states we bucket every metric sample into.
///
/// `terminated` is inferred, not directly observed: Flutter/iOS/Android give
/// no reliable callback when a process is actually killed, so we synthesize
/// a `terminated` span between the last known lifecycle event of a session
/// and the next cold start.
enum AppStateBucket { foreground, background, terminated }

extension AppStateBucketLabel on AppStateBucket {
  String get label {
    switch (this) {
      case AppStateBucket.foreground:
        return 'Foreground';
      case AppStateBucket.background:
        return 'Background';
      case AppStateBucket.terminated:
        return 'Terminated';
    }
  }
}
