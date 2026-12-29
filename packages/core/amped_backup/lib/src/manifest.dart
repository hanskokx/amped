/// The layout of the backup file. Raise it when the layout changes, add a step
/// to `formatUpgrades`, and keep the old release's fixture.
const int backupFormatVersion = 1;

/// Who made a backup, and when.
class BackupManifest {
  BackupManifest({
    required this.appVersion,
    required this.platform,
    required this.createdAt,
    this.formatVersion = backupFormatVersion,
  });

  /// Throws when a field is missing or of the wrong kind.
  factory BackupManifest.fromJson(Map<String, Object?> json) => BackupManifest(
    formatVersion: json["formatVersion"]! as int,
    appVersion: json["appVersion"]! as String,
    platform: json["platform"]! as String,
    createdAt: DateTime.parse(json["createdAt"]! as String),
  );

  final int formatVersion;
  final String appVersion;

  /// `Platform.operatingSystem` of the machine that made it.
  final String platform;

  /// In UTC.
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    "formatVersion": formatVersion,
    "appVersion": appVersion,
    "platform": platform,
    "createdAt": createdAt.toUtc().toIso8601String(),
  };
}
