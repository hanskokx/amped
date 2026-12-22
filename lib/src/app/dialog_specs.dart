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
import "package:amped_visualization/amped_visualization.dart";
import "package:material_ui/material_ui.dart";

import "../common/amped_dialog.dart";
import "../common/item_info.dart";
import "../dialogs/about_window.dart";
import "../dialogs/bug_report_page.dart";
import "../dialogs/clear_library_page.dart";
import "../dialogs/edit_metadata_page.dart";
import "../dialogs/remote_login_page.dart";
import "../dialogs/remove_source_page.dart";
import "../dialogs/resume_page.dart";
import "../dialogs/startup_recovery_page.dart";
import "amped_shell.dart";
import "dialog_registry.dart";
import "dialog_windows.dart";
import "fullscreen_video.dart";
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
        ),
      ),
    )
    ..register(
      AmpedDialog.about,
      DialogSpec(
        // Tall enough for its tabs, the Buy Me a Coffee button and the bug
        // report's note.
        size: const Size(400, 580),
        resizable: false,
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
        size: const Size(640, 480),
        title: (text) => text.ampedVisualizationWindow,
        themed: false,
        body: (shell, _) => VisFlow(host: shell.vis, fullscreen: true),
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
        body: (shell, _) => switch (shell.skinStudio.controller) {
          final studio? => SkinStudioFlow(
            key: ObjectKey(studio),
            controller: studio,
            host: shell.skinStudio,
          ),
          null => const SizedBox(),
        },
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
      AmpedDialog.ripDisc,
      DialogSpec(
        size: const Size(520, 330),
        resizable: false,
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
            // A podcast the device is subscribed to can be unsubscribed
            // from here, as it can from the library's menu of it.
            final subscription = shell.sources.subscriptionOf([
              for (final track in collection.tracks) track.path,
            ]);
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
              onUnsubscribe: subscription == null
                  ? null
                  : () => unawaited(_unsubscribe(shell, subscription)),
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

/// Removes the subscribed podcast [source] behind the Item Information
/// window's Unsubscribe button, through the same confirmation the library's
/// menu of it asks, the window closing once the podcast is gone.
Future<void> _unsubscribe(AmpedShell shell, RemoteSourceConfig source) async {
  await shell.libraryMenus.removeSource(source);
  if (shell.sources.typeOf(source.id) == null) {
    shell.requests.closeItemInfo();
  }
}
