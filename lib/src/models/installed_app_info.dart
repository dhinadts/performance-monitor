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
}
