import "dart:async";

import "package:amped_file_info/amped_file_info.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_tags/amped_tags.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_vis_studio/amped_vis_studio.dart" show StudioView;
import "package:amped_visualization/amped_visualization.dart";
import "package:material_ui/material_ui.dart";

import "../app/dialog_registry.dart";
import "../app/fullscreen_video.dart";
import "../common/amped_dialog.dart";
import "../features/preferences/screens/preferences_screen.dart";
import "about_window.dart";
import "bug_report_page.dart";
import "dialog_windows.dart";
import "edit_metadata_page.dart";
import "remote_login_page.dart";
import "resume_page.dart";
import "startup_recovery_page.dart";

/// Registers every dialog the app opens: its window's title and contents.
void registerAmpedDialogs(DialogRegistry registry) {
  registry
    ..register(
      AmpedDialog.presets,
      DialogSpec(
        title: (text) => text.ampedPresetsTitle,
        body: (shell, dialog) => SkinnedDialog(shell: shell, dialog: dialog),
      ),
    )
    ..register(
      AmpedDialog.searchPlaylist,
      DialogSpec(
        title: (text) => text.jumpToFileTitle,
        body: (shell, dialog) => SkinnedDialog(shell: shell, dialog: dialog),
      ),
    )
    ..register(
      AmpedDialog.artwork,
      DialogSpec(
        title: (text) => text.artworkTitle,
        body: (shell, dialog) => SkinnedDialog(shell: shell, dialog: dialog),
      ),
    )
    ..register(
      AmpedDialog.preferences,
      DialogSpec(
        title: (text) => text.ampedPreferencesTitle,
        body: (shell, _) => PreferencesScreen(shell: shell),
      ),
    )
    ..register(
      AmpedDialog.about,
      DialogSpec(
        title: (text) => text.aboutAmpedTitle,
        body: (shell, _) => AboutWindow(
          skin: shell.skin.wasabi,
          host: shell.wasabiHost,
        ),
      ),
    )
    ..register(
      AmpedDialog.vis,
      DialogSpec(
        title: (text) => text.ampedVisualizationWindow,
        themed: false,
        body: (shell, _) => VisWindowContent(host: shell.vis, fullscreen: true),
      ),
    )
    ..register(
      AmpedDialog.video,
      DialogSpec(
        title: (text) => text.ampedVideoWindow,
        themed: false,
        body: (shell, _) => FullscreenVideo(shell: shell),
      ),
    )
    ..register(
      AmpedDialog.visStudio,
      DialogSpec(
        title: (text) => text.visStudioTitle,
        body: (shell, _) => switch (shell.studio) {
          final studio? => StudioView(
            key: ObjectKey(studio),
            controller: studio,
          ),
          null => const SizedBox(),
        },
      ),
    )
    ..register(
      AmpedDialog.editMetadata,
      DialogSpec(
        title: (text) => text.editMetadataTitle,
        body: (shell, _) => EditMetadataPage(
          key: ObjectKey(shell.requests.editMetadataPaths),
          paths: shell.requests.editMetadataPaths,
          read: readAllFileTagsInBackground,
          save: shell.tags.saveFileTags,
          onClose: () => shell.dialogManager.close(AmpedDialog.editMetadata),
        ),
      ),
    )
    ..register(
      AmpedDialog.remoteLogin,
      DialogSpec(
        title: (text) => text.remoteLoginTitle,
        body: (shell, _) => RemoteLoginPage(
          key: ObjectKey(shell.requests.remoteLoginRequest),
          request: shell.requests.remoteLoginRequest,
          onAnswer: shell.requests.answerRemoteLogin,
        ),
      ),
    )
    ..register(
      AmpedDialog.resume,
      DialogSpec(
        title: (text) => text.resumeTitle,
        body: (shell, _) => ResumePage(
          key: ObjectKey(shell.requests.resumeRequest),
          title: shell.requests.resumeRequest?.title ?? "",
          position: shell.requests.resumeRequest?.position ?? Duration.zero,
          onAnswer: (resume) => shell.requests.answerResume(resume: resume),
        ),
      ),
    )
    ..register(
      AmpedDialog.bugReport,
      DialogSpec(
        title: (text) => text.aboutReportBug,
        body: (shell, _) => BugReportPage(
          opened: shell.requests.bugReportOpened,
          onClose: () => shell.dialogManager.close(AmpedDialog.bugReport),
        ),
      ),
    )
    ..register(
      AmpedDialog.startupRecovery,
      DialogSpec(
        title: (text) => text.startupRecoveryTitle,
        body: (shell, _) => StartupRecoveryPage(
          skin: shell.skins.skippedSkin?.name ?? "",
          canReset: shell.skippedSkinHasSettings,
          onAnswer: (choice) => unawaited(shell.answerStartupRecovery(choice)),
        ),
      ),
    )
    ..register(
      AmpedDialog.update,
      DialogSpec(
        title: (text) => text.updateTitle,
        body: (shell, _) => UpdatesFlow(
          key: ObjectKey(shell.updates.state.release),
          bloc: shell.updates,
          onClose: shell.requests.closeUpdate,
          onOpenLink: shell.requests.openLink,
        ),
      ),
    )
    ..register(
      AmpedDialog.fileInfo,
      DialogSpec(
        title: (text) => text.fileInfoTitle,
        body: (shell, _) => FileInfoFlow(
          key: ValueKey(shell.requests.fileInfoPath),
          path: shell.requests.fileInfoPath ?? "",
          save: shell.tags.saveFileTags,
          openImage: shell.tags.openArtworkImage,
          storeImage: shell.covers.storeCover,
          exportImage: shell.tags.saveArtworkAs,
          onClose: shell.requests.closeFileInfo,
          lookup: lookUpTags,
        ),
      ),
    );
}
