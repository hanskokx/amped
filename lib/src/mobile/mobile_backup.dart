import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";

import "../app/backup_actions.dart";
import "../app/backup_parts.dart";
import "../dialogs/restore_backup_page.dart";
import "../dialogs/restore_result_page.dart";
import "mobile_shell.dart";

/// "Back up" and "Restore" on a phone: a backup is offered to other apps, and
/// picked with the system's file picker.
BackupActions mobileBackupActions(MobileShell shell) => BackupActions(
  service: () async => backupService(
    store: Injector.instance<KeyValueStore>(),
    support: (await getApplicationSupportDirectory()).path,
    appVersion: shell.player.version,
  ),
  save: shell.save,
  localizations: shell.localizations,
  // Any file: Android hands one over under whatever type its keeper says.
  pickFile: () async => (await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: "backups",
        mimeTypes: ["*/*"],
        uniformTypeIdentifiers: ["public.item"],
      ),
    ],
  ))?.path,
  savePath: (name) async {
    // The folder that Android lends other apps files from.
    final folder = await Directory(
      "${(await getTemporaryDirectory()).path}/amped_share",
    ).create(recursive: true);
    return "${folder.path}/$name";
  },
  share: shell.bridge.shareFile,
  // Android keeps Amped running for its music, through Back, Home and a
  // swipe, so only ending it gets a restore applied.
  canQuit: Platform.isAndroid,
  confirm: (details) async {
    final context = shell.navigatorKey.currentContext;
    return context != null && await confirmRestore(context, details);
  },
  notify: (notice) async {
    final context = shell.navigatorKey.currentContext;
    if (context == null) return;
    await showNotice(
      context,
      notice,
      quit: () {
        shell.player.stop();
        AppLogging.markClean();
        exit(0);
      },
    );
  },
);

/// Whether to overwrite the setup with the backup [details] describes.
Future<bool> confirmRestore(BuildContext context, String details) async {
  final agreed = await showPlatformDialog<bool>(
    context: context,
    builder: (context) => PlatformDialog(
      content: RestoreBackupPage(
        details: details,
        onAnswer: (restore) => Navigator.of(context).pop(restore),
      ),
    ),
  );
  return agreed ?? false;
}

/// Shows [notice]; [quit] ends Amped, where the notice offers that.
Future<void> showNotice(
  BuildContext context,
  RestoreNotice notice, {
  VoidCallback? quit,
}) => showPlatformDialog<void>(
  context: context,
  builder: (context) => PlatformDialog(
    content: RestoreResultPage(
      title: notice.title,
      kind: notice.kind,
      lines: notice.lines,
      onClose: () => Navigator.of(context).pop(),
      onQuit: notice.offersQuit ? quit : null,
    ),
  ),
);
