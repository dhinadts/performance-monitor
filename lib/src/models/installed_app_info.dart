class InstalledAppInfo {
  const InstalledAppInfo({
    required this.packageName,
    required this.appName,
    this.versionName,
    required this.versionCode,
    required this.isEnabled,
    required this.isSystemApp,
    required this.isCurrentApp,
  });

  final String packageName;
  final String appName;
  final String? versionName;
  final int versionCode;
  final bool isEnabled;
  final bool isSystemApp;
  final bool isCurrentApp;

  factory InstalledAppInfo.fromMap(Map<dynamic, dynamic> map) {
    return InstalledAppInfo(
      packageName: map['packageName'] as String,
      appName: map['appName'] as String,
      versionName: map['versionName'] as String?,
      versionCode: (map['versionCode'] as num).toInt(),
      isEnabled: map['isEnabled'] as bool,
      isSystemApp: map['isSystemApp'] as bool,
      isCurrentApp: map['isCurrentApp'] as bool,
    );
  }

  // Package name uniquely identifies an installed app on Android. Without
  // this, two InstalledAppInfo instances for the same app (e.g. one held in
  // dashboard state from a previous load, one freshly fetched) compare
  // unequal by default identity — which breaks DropdownButtonFormField's
  // "exactly one matching item" requirement whenever the list is refreshed
  // out from under a previously-selected value.
  @override
  bool operator ==(Object other) => other is InstalledAppInfo && other.packageName == packageName;

  @override
  int get hashCode => packageName.hashCode;
}
