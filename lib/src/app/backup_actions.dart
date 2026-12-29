import "package:amped_backup/amped_backup.dart";
import "package:amped_l10n/amped_l10n.dart";

/// Something to tell the user about a backup or a restore.
typedef RestoreNotice = ({String title, List<String> lines, bool offersQuit});

const Map<String, String> _platformNames = {
  "android": "Android",
  "ios": "iOS",
  "linux": "Linux",
  "macos": "macOS",
  "windows": "Windows",
};

/// "Back up" and "Restore", on the desktop and on phones: what is asked and
/// said on the way. The app says how files are picked and how it asks.
class BackupActions {
  BackupActions({
    required this.service,
    required this.localizations,
    required this.pickFile,
    required this.savePath,
    required this.confirm,
    required this.notify,
    this.share,
    this.now = DateTime.now,
  });

  final Future<BackupService> Function() service;
  final AppLocalizations localizations;

  /// The backup to restore; null when cancelled.
  final Future<String?> Function() pickFile;

  /// Where to write a backup suggested as [name]; null when cancelled.
  final Future<String?> Function(String name) savePath;

  /// Offers the written backup to other apps, on phones; null on the desktop,
  /// where it is already where the user put it.
  final Future<void> Function(String path)? share;

  /// Whether to overwrite the setup with the backup [details] describes.
  final Future<bool> Function(String details) confirm;

  final Future<void> Function(RestoreNotice notice) notify;
  final DateTime Function() now;

  Future<void> backUp() async {
    final path = await savePath("Amped backup ${_day(now())}.ampcfg");
    if (path == null) return;
    final made = await (await service()).create(path);
    if (made.isFailure) return _fail(made.error);
    await share?.call(path);
  }

  /// Restores the backup at [path], or one the user picks. Nothing changes
  /// before they agree to it.
  Future<void> restore([String? path]) async {
    final file = path ?? await pickFile();
    if (file == null) return;
    final backups = await service();
    final inspected = await backups.inspect(file);
    if (inspected.isFailure) return _fail(inspected.error);
    final manifest = inspected.value;
    final agreed = await confirm(
      localizations.restoreWarningDetails(
        _day(manifest.createdAt.toLocal()),
        manifest.appVersion,
        _platformNames[manifest.platform] ?? manifest.platform,
      ),
    );
    if (!agreed) return;
    final staged = await backups.stage(file);
    if (staged.isFailure) return _fail(staged.error);
    await notify((
      title: localizations.backupTitle,
      lines: [
        if (share == null)
          localizations.restoreRestartDesktop
        else
          localizations.restoreRestartMobile,
      ],
      offersQuit: share == null,
    ));
  }

  /// Says how a restore applied at this start ended, once.
  Future<void> showOutcome() async {
    final report = await (await service()).takeOutcome();
    if (report == null) return;
    await notify(switch (report.outcome) {
      RestoreOutcome.rolledBack => (
        title: localizations.backupTitle,
        lines: [localizations.restoreRolledBack],
        offersQuit: false,
      ),
      RestoreOutcome.applied => (
        title: localizations.restoreDone,
        lines: [
          if (report.missing.isNotEmpty) localizations.restoreMissingPaths,
          for (final (:folder, :count) in report.missing) "$folder ($count)",
          if (report.videoFolders.isNotEmpty) localizations.restoreVideoFolders,
          ...report.videoFolders,
          localizations.restoreSignIn,
        ],
        offersQuit: false,
      ),
    });
  }

  Future<void> _fail(BackupFailure failure) => notify((
    title: localizations.backupTitle,
    lines: [
      switch (failure) {
        BackupFailure.damaged ||
        BackupFailure.tooLarge => localizations.backupDamaged,
        BackupFailure.newerRelease => localizations.backupNewer,
        BackupFailure.writeFailed => localizations.backupFailed,
      },
    ],
    offersQuit: false,
  ));

  String _day(DateTime date) => date.toIso8601String().substring(0, 10);
}
