import "package:amped_backup/amped_backup.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:path/path.dart" as p;

/// Something to tell the user about a backup or a restore.
typedef RestoreNotice = ({
  String title,
  NoticeKind kind,
  List<String> lines,
  bool offersQuit,
});

/// What a [RestoreNotice] is about: a restore waiting for Amped to open again,
/// one that is done, or something that went wrong.
enum NoticeKind { restart, done, failed }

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
    required this.save,
    required this.localizations,
    required this.pickFile,
    required this.savePath,
    required this.confirm,
    required this.notify,
    this.share,
    bool? canQuit,
    this.now = DateTime.now,
  }) : canQuit = canQuit ?? share == null;

  final Future<BackupService> Function() service;

  /// Writes what is only in memory, so that the backup holds it.
  final Future<void> Function() save;
  final AppLocalizations localizations;

  /// The backup to restore; null when cancelled.
  final Future<String?> Function() pickFile;

  /// Where to write a backup suggested as [name]; null when cancelled.
  final Future<String?> Function(String name) savePath;

  /// Offers the written backup to other apps, on phones; null on the desktop,
  /// where it is already where the user put it.
  final Future<void> Function(String path)? share;

  /// Whether Amped can end itself, so that a restore is applied when it opens
  /// again. An iPhone's apps can't; swiping one away ends it.
  final bool canQuit;

  /// Whether to overwrite the setup with the backup [details] describes: its
  /// file's name, then when and where it was made.
  final Future<bool> Function(String details) confirm;

  final Future<void> Function(RestoreNotice notice) notify;
  final DateTime Function() now;

  Future<void> backUp() async {
    final path = await savePath("Amped backup ${_day(now())}.ampcfg");
    if (path == null) return;
    await save();
    final made = await (await service()).create(path);
    if (made.isFailure) {
      return _fail(localizations.backupSaveFailedTitle, made.error);
    }
    await share?.call(path);
  }

  /// Restores the backup at [path], or one the user picks. Nothing changes
  /// before they agree to it.
  Future<void> restore([String? path]) async {
    final file = path ?? await pickFile();
    if (file == null) return;
    final backups = await service();
    final inspected = await backups.inspect(file);
    if (inspected.isFailure) {
      return _fail(localizations.restoreFailedTitle, inspected.error);
    }
    final manifest = inspected.value;
    final made = manifest.createdAt.toLocal();
    final from = localizations.restoreWarningDetails(
      made,
      made,
      manifest.appVersion,
      _platformNames[manifest.platform] ?? manifest.platform,
    );
    final agreed = await confirm("${p.basename(file)}\n$from");
    if (!agreed) return;
    final staged = await backups.stage(file);
    if (staged.isFailure) {
      return _fail(localizations.restoreFailedTitle, staged.error);
    }
    await notify((
      title: localizations.restoreRestartTitle,
      kind: NoticeKind.restart,
      lines: [
        if (canQuit)
          localizations.restoreRestartDesktop
        else
          localizations.restoreRestartMobile,
      ],
      offersQuit: canQuit,
    ));
  }

  /// Says how a restore applied at this start ended, once.
  Future<void> showOutcome() async {
    final report = await (await service()).takeOutcome();
    if (report == null) return;
    await notify(switch (report.outcome) {
      RestoreOutcome.rolledBack => (
        title: localizations.restoreFailedTitle,
        kind: NoticeKind.failed,
        lines: [localizations.restoreRolledBack],
        offersQuit: false,
      ),
      RestoreOutcome.failed => (
        title: localizations.restoreFailedTitle,
        kind: NoticeKind.failed,
        lines: [localizations.restoreNotPutBack, report.safetyFolder],
        offersQuit: false,
      ),
      RestoreOutcome.applied => (
        title: localizations.restoreDone,
        kind: NoticeKind.done,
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

  Future<void> _fail(String title, BackupFailure failure) => notify((
    title: title,
    kind: NoticeKind.failed,
    lines: [
      switch (failure) {
        BackupFailure.damaged => localizations.backupDamaged,
        BackupFailure.tooLarge => localizations.backupTooLarge,
        BackupFailure.newerRelease => localizations.backupNewer,
        BackupFailure.writeFailed => localizations.backupFailed,
      },
    ],
    offersQuit: false,
  ));

  String _day(DateTime date) => date.toIso8601String().substring(0, 10);
}
