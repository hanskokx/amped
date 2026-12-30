import "dart:async";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_file_info/amped_file_info.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_remote_sources/amped_remote_sources.dart"
    show AddPodcastFlow;
import "package:amped_skin_studio/amped_skin_studio.dart" show SkinStudioFlow;
import "package:amped_skins/amped_skins.dart";
import "package:amped_tags/amped_tags.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_vis_studio/amped_vis_studio.dart" show StudioFlow;
import "package:material_ui/material_ui.dart";

import "../common/amped_dialog.dart";
import "../common/item_info.dart";
import "../dialogs/about_window.dart";
import "../dialogs/bug_report_page.dart";
import "../dialogs/clear_library_page.dart";
import "../dialogs/edit_metadata_page.dart";
import "../dialogs/recover_playlist_page.dart";
import "../dialogs/remote_login_page.dart";
import "../dialogs/remove_source_page.dart";
import "../dialogs/restore_backup_page.dart";
import "../dialogs/restore_result_page.dart";
import "../dialogs/resume_page.dart";
import "../dialogs/startup_recovery_page.dart";
import "../dialogs/unsubscribe_page.dart";
import "backup_actions.dart";
import "bookmark_menu.dart";
import "dialog_registry.dart";
import "dialog_windows.dart";
import "fullscreen_video.dart";
import "fullscreen_vis.dart";
import "preferences_screen.dart";

/// Registers every dialog the app opens: its window's title and contents.
void registerAmpedDialogs(DialogRegistry registry) {
  registry
    ..register(
      AmpedDialog.presets,
      DialogSpec(
        size: const Size(275, 190),
        skinned: true,
        title: (text) => text.ampedPresetsTitle,
        body: PresetsDialog.new,
      ),
    )
    ..register(
      AmpedDialog.searchPlaylist,
      DialogSpec(
        size: const Size(275, 190),
        skinned: true,
        title: (text) => text.jumpToFileTitle,
        body: SearchPlaylistDialog.new,
      ),
    )
    ..register(
      AmpedDialog.artwork,
      DialogSpec(
        size: const Size(300, 320),
        skinned: true,
        title: (text) => text.artworkTitle,
        body: ArtworkDialog.new,
      ),
    )
    ..register(
      AmpedDialog.preferences,
      DialogSpec(
        // Wide enough for Skins > Installed: beside the page tree (200) and the
        // skin preview (300), the list needs room for a skin's name while its
        // removal is being confirmed.
        size: const Size(860, 560),
        minSize: const Size(860, 560),
        title: (text) => text.ampedPreferencesTitle,
        body: (shell, _) => PreferencesScreen(
          navigation: shell.preferences,
          registry: shell.preferencePages,
          offersCoffee: shell.offersCoffee,
        ),
      ),
    )
    ..register(
      AmpedDialog.about,
      DialogSpec(
        // Tall enough for its tabs, the card of links and the bug report's
        // note.
        size: const Size(400, 584),
        resizable: false,
        title: (text) => text.aboutAmpedTitle,
        body: (shell, _) => AboutWindow(
          skin: shell.skin.wasabi,
          host: shell.wasabiHost,
        ),
      ),
    )
    ..register(
      AmpedDialog.licenses,
      DialogSpec(
        size: const Size(520, 640),
        title: (text) => text.aboutLicenses,
        body: (shell, _) => const AmpedLicenses(),
      ),
    )
    ..register(
      AmpedDialog.vis,
      DialogSpec(
        size: const Size(640, 480),
        title: (text) => text.ampedVisualizationWindow,
        themed: false,
        body: (shell, _) => FullscreenVisualizer(shell: shell),
      ),
    )
    ..register(
      AmpedDialog.video,
      DialogSpec(
        size: const Size(640, 480),
        title: (text) => text.ampedVideoWindow,
        themed: false,
        body: (shell, _) => FullscreenVideo(shell: shell),
      ),
    )
    ..register(
      AmpedDialog.visStudio,
      DialogSpec(
        size: const Size(1100, 720),
        minSize: const Size(1000, 600),
        title: (text) => text.visStudioTitle,
        body: (shell, _) => switch (shell.studio) {
          final studio? => StudioFlow(
            key: ObjectKey(studio),
            controller: studio,
          ),
          null => const SizedBox(),
        },
      ),
    )
    ..register(
      AmpedDialog.skinStudio,
      DialogSpec(
        size: const Size(1100, 720),
        minSize: const Size(900, 560),
        title: (text) => text.skinStudioWindowTitle,
        body: (shell, _) => SkinStudioFlow(
          controller: shell.skinStudio.controller,
          host: shell.skinStudio,
        ),
      ),
    )
    ..register(
      AmpedDialog.editMetadata,
      DialogSpec(
        size: const Size(520, 600),
        minSize: const Size(520, 600),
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
        size: const Size(440, 300),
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
        size: const Size(420, 170),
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
      AmpedDialog.clearLibrary,
      DialogSpec(
        size: const Size(420, 200),
        title: (text) => text.mlClearLibraryConfirmTitle,
        body: (shell, _) => ClearLibraryPage(
          key: ObjectKey(shell.requests.clearLibraryRequest),
          watchFolders:
              shell.requests.clearLibraryRequest?.watchFolders ?? false,
          onAnswer: (clear) => shell.requests.answerClearLibrary(clear: clear),
        ),
      ),
    )
    ..register(
      AmpedDialog.restoreBackup,
      DialogSpec(
        size: const Size(420, 360),
        title: (text) => text.backupTitle,
        body: (shell, _) => RestoreBackupPage(
          key: ObjectKey(shell.requests.restoreBackupRequest),
          details: shell.requests.restoreBackupRequest?.details ?? "",
          fill: true,
          onAnswer: (restore) =>
              shell.requests.answerRestoreBackup(restore: restore),
        ),
      ),
    )
    ..register(
      AmpedDialog.restoreResult,
      DialogSpec(
        size: const Size(420, 300),
        title: (text) => text.backupTitle,
        body: (shell, _) => RestoreResultPage(
          key: ObjectKey(shell.requests.restoreNotice),
          title: shell.requests.restoreNotice?.title ?? "",
          kind: shell.requests.restoreNotice?.kind ?? NoticeKind.done,
          lines: shell.requests.restoreNotice?.lines ?? const [],
          fill: true,
          onClose: shell.requests.closeRestoreNotice,
          onQuit: shell.requests.restoreNotice?.offersQuit ?? false
              ? () => unawaited(shell.quitSequence.quit())
              : null,
        ),
      ),
    )
    ..register(
      AmpedDialog.removeSource,
      DialogSpec(
        size: const Size(420, 170),
        title: (text) => text.libraryRemoveSource,
        body: (shell, _) => RemoveSourcePage(
          key: ObjectKey(shell.requests.removeSourceRequest),
          question: shell.requests.removeSourceRequest?.question ?? "",
          onAnswer: (remove) =>
              shell.requests.answerRemoveSource(remove: remove),
        ),
      ),
    )
    ..register(
      AmpedDialog.unsubscribe,
      DialogSpec(
        size: const Size(440, 340),
        minSize: const Size(360, 280),
        title: (text) => text.mlMenuUnsubscribe,
        body: (shell, _) {
          final podcast = shell.requests.unsubscribeRequest;
          if (podcast == null) return const SizedBox.shrink();
          return UnsubscribePage(
            key: ObjectKey(podcast),
            sources: shell.sources,
            podcast: podcast,
            onClose: () => shell.dialogManager.close(AmpedDialog.unsubscribe),
          );
        },
      ),
    )
    ..register(
      AmpedDialog.skinBundle,
      DialogSpec(
        size: const Size(620, 520),
        minSize: const Size(360, 280),
        title: (text) => text.skinBundleTitle,
        body: (shell, _) => SkinBundlePicker(
          skins: shell.skins,
          previewer: shell.skinPreviewer,
          onDone: () => shell.dialogManager.close(AmpedDialog.skinBundle),
        ),
      ),
    )
    ..register(
      AmpedDialog.addPodcast,
      DialogSpec(
        size: const Size(520, 480),
        minSize: const Size(400, 320),
        title: (text) => text.podcastAddTitle,
        body: (shell, _) => AddPodcastFlow(
          key: ObjectKey(shell.requests.addPodcastRequest),
          sources: shell.sources,
          initial: shell.requests.addPodcastRequest?.initial,
          onClose: () => shell.dialogManager.close(AmpedDialog.addPodcast),
        ),
      ),
    )
    ..register(
      AmpedDialog.bugReport,
      DialogSpec(
        size: const Size(420, 200),
        resizable: false,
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
        size: const Size(600, 260),
        title: (text) => text.startupRecoveryTitle,
        body: (shell, _) => StartupRecoveryPage(
          skin: shell.skins.skippedSkin?.name ?? "",
          canReset: shell.skippedSkinHasSettings,
          onAnswer: (choice) => unawaited(shell.answerStartupRecovery(choice)),
        ),
      ),
    )
    ..register(
      AmpedDialog.recoverPlaylist,
      DialogSpec(
        size: const Size(480, 180),
        title: (text) => text.recoverPlaylistTitle,
        body: (shell, _) => RecoverPlaylistPage(
          onAnswer: (recover) =>
              unawaited(shell.answerPlaylistRecovery(recover: recover)),
        ),
      ),
    )
    ..register(
      AmpedDialog.ripDisc,
      DialogSpec(
        size: const Size(640, 620),
        minSize: const Size(520, 520),
        title: (text) => lookupAudioCdLocalizations(
          Locale(text.localeName.split("_").first),
        ).ripTitle,
        body: (shell, _) => switch (shell.requests.ripBloc) {
          final bloc? => RipFlow(
            key: ObjectKey(bloc),
            bloc: bloc,
            title: shell.requests.ripTitle,
            options: bloc.options ?? shell.ripSettings.options,
            chooseFolder: shell.chooseRipFolder,
            onClose: shell.requests.closeRip,
          ),
          null => const SizedBox(),
        },
      ),
    )
    ..register(
      AmpedDialog.editDisc,
      DialogSpec(
        size: const Size(640, 560),
        minSize: const Size(480, 360),
        title: (text) => lookupAudioCdLocalizations(
          Locale(text.localeName.split("_").first),
        ).editDiscTitle,
        body: (shell, _) => switch (shell.requests.editedDisc) {
          final disc? => DiscEditFlow(
            key: ObjectKey(disc),
            disc: disc,
            tracks: shell.requests.editedTracks,
            onSave: (edits) =>
                unawaited(shell.audioCd?.editMetadata(disc, edits)),
            onClose: shell.requests.closeEditDisc,
          ),
          null => const SizedBox(),
        },
      ),
    )
    ..register(
      AmpedDialog.update,
      DialogSpec(
        // Its width fits the notes as the changelog wraps them, at 80 columns (up
        // to 568 pixels in the macOS font), with the padding and the
        // scrollbar beside them.
        size: const Size(620, 520),
        resizable: false,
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
      AmpedDialog.radio,
      DialogSpec(
        size: const Size(760, 560),
        minSize: const Size(560, 360),
        title: (text) => lookupRadioLocalizations(
          Locale(text.localeName.split("_").first),
        ).radioTitle,
        body: (shell, _) => RadioFlow(
          bloc: shell.radio,
          onPlay: (station) =>
              unawaited(shell.files.playLocation(station.streamUrl)),
          onAdd: (station) =>
              unawaited(shell.files.addLocation(station.streamUrl)),
          stationItems: (station) => stationBookmarkItems(
            shell.localizations,
            shell.bookmarkActions,
            station,
          ),
        ),
      ),
    )
    ..register(
      AmpedDialog.fileInfo,
      DialogSpec(
        size: const Size(600, 440),
        minSize: const Size(600, 440),
        title: (text) => text.fileInfoTitle,
        body: (shell, _) => FileInfoFlow(
          key: ValueKey(shell.requests.fileInfoPath),
          path: shell.requests.fileInfoPath ?? "",
          save: shell.tags.saveFileTags,
          openImage: shell.tags.openArtworkImage,
          storeImage: shell.covers.storeCover,
          exportImage: shell.tags.saveArtworkAs,
          video: MediaFiles.isVideo(shell.requests.fileInfoPath ?? ""),
          audiobookFolder:
              shell.watchFolders.kindOf(shell.requests.fileInfoPath ?? "") ==
              FolderKind.audiobooks,
          onClose: shell.requests.closeFileInfo,
          lookup: lookUpTags,
          source: ItemInfo.sourceLabel(
            shell.requests.fileInfoPath ?? "",
            shell.localizations,
            shell.sources,
          ),
        ),
      ),
    )
    ..register(
      AmpedDialog.itemInfo,
      DialogSpec(
        size: const Size(480, 420),
        minSize: const Size(360, 280),
        title: (text) => text.itemInfoTitle,
        body: (shell, _) {
          final cover = ItemInfo.coverReader(
            shell.sources,
            shell.covers.readCoverBytes,
          );
          final collection = shell.requests.itemInfoCollection;
          if (collection != null) {
            return ItemInfoList(
              key: ValueKey(collection.title),
              items: [
                ItemInfo.collection(
                  collection,
                  text: shell.localizations,
                  sources: shell.sources,
                ),
              ],
              readCover: cover,
            );
          }
          final entries = {
            for (final entry in shell.player.playlist.entries)
              entry.location: entry,
          };
          return ItemInfoList(
            items: [
              for (final location in shell.requests.itemInfoLocations)
                ItemInfo.of(
                  location,
                  text: shell.localizations,
                  sources: shell.sources,
                  entry: entries[location],
                ),
            ],
            readCover: cover,
          );
        },
      ),
    );
}
