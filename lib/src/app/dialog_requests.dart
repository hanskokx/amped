import "dart:async";
import "dart:collection";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_podcast/amped_podcast.dart" show PodcastSearchResult;
import "package:flutter/widgets.dart"
    show ImageConfiguration, ImageProvider, ImageStream, ImageStreamListener;
import "package:url_launcher/url_launcher.dart";

import "../common/amped_dialog.dart";
import "../dialogs/bug_report.dart";
import "../player/player_state.dart";
import "backup_actions.dart";
import "dialog_manager.dart";

/// What the File Info, Edit Metadata and network sign-in dialogs are asked
/// to show, and how they are answered.
class DialogRequests {
  DialogRequests({required this.player, required this._dialogs});

  final PlayerState player;
  final DialogManager _dialogs;

  /// The File Info dialog's window was closed from its title bar: a Cancel.
  void fileInfoDismissed() {
    _fileInfoQueue.clear();
    fileInfoPath = null;
  }

  /// The file the File Info dialog shows.
  String? fileInfoPath;

  /// The files whose File Info dialog comes up after the one showing.
  final Queue<String> _fileInfoQueue = Queue();

  /// The items the Item Information dialog lists.
  List<String> itemInfoLocations = const [];

  /// Opens the File Info dialog on each of [paths] in turn, the next when
  /// one is closed with OK, and none more after Cancel (the playlist's
  /// `ID_PE_ID3` loop in Pledit.cpp). URLs, which are no files, are listed
  /// in the Item Information dialog instead.
  void showFileInfo(Iterable<String> paths) {
    final items = paths.where((path) => path.contains("://")).toList();
    _fileInfoQueue
      ..clear()
      ..addAll(paths.where((path) => !path.contains("://")));
    _nextFileInfo();
    if (items.isNotEmpty) showItemInfo(items);
  }

  /// The podcast, audiobook or show the Item Information dialog is about,
  /// when it is not about [itemInfoLocations].
  SourceCollection? itemInfoCollection;

  /// Opens the Item Information dialog on [collection].
  void showCollectionInfo(SourceCollection collection) {
    itemInfoCollection = collection;
    itemInfoLocations = const [];
    _reopenItemInfo();
  }

  /// Opens the Item Information dialog on [locations].
  void showItemInfo(List<String> locations) {
    itemInfoCollection = null;
    itemInfoLocations = locations;
    _reopenItemInfo();
  }

  void _reopenItemInfo() {
    if (_dialogs.windows.containsKey(AmpedDialog.itemInfo)) {
      _dialogs.close(AmpedDialog.itemInfo);
    }
    _dialogs.open(AmpedDialog.itemInfo);
  }

  /// Closes the Item Information dialog, its item being gone: a podcast
  /// unsubscribed from the window's own button.
  void closeItemInfo() {
    itemInfoCollection = null;
    itemInfoLocations = const [];
    if (_dialogs.windows.containsKey(AmpedDialog.itemInfo)) {
      _dialogs.close(AmpedDialog.itemInfo);
    }
  }

  /// Playlist > View file info... (Alt+3 in the playlist): the selected
  /// entries.
  void showSelectedFileInfo() {
    final playlist = player.playlist;
    final entries = playlist.entries;
    showFileInfo([
      for (final i in playlist.selected.toList()..sort())
        if (i < entries.length) entries[i].location,
    ]);
  }

  /// Alt+3 in the main window (`EDIT_ID3`): the current file.
  void showCurrentFileInfo() {
    final entry = player.playlist.currentEntry;
    if (entry != null) showFileInfo([entry.location]);
  }

  void _nextFileInfo() {
    if (_fileInfoQueue.isEmpty) {
      fileInfoPath = null;
      if (_dialogs.windows.containsKey(AmpedDialog.fileInfo)) {
        _dialogs.close(AmpedDialog.fileInfo);
      }
      return;
    }
    fileInfoPath = _fileInfoQueue.removeFirst();
    _dialogs.open(AmpedDialog.fileInfo);
  }

  /// The File Info dialog's OK (after saving) or Cancel.
  void closeFileInfo({required bool ok}) {
    if (!ok) _fileInfoQueue.clear();
    _nextFileInfo();
  }

  /// What the network share sign-in dialog asks, while it is open.
  RemoteLoginRequest? remoteLoginRequest;

  /// The questions for that dialog: a media source's and typed addresses'.
  late final RemoteLoginQueue _logins = RemoteLoginQueue(
    show: (request) {
      remoteLoginRequest = request;
      _dialogs.open(AmpedDialog.remoteLogin);
      return true;
    },
    close: () {
      if (_dialogs.windows.containsKey(AmpedDialog.remoteLogin)) {
        _dialogs.close(AmpedDialog.remoteLogin);
      }
    },
  );

  /// Asks for the name and password of a network share in a dialog; null
  /// when it is cancelled. Asked one at a time ([RemoteLoginQueue]).
  Future<RemoteLogin?> promptRemoteLogin(RemoteLoginRequest request) =>
      _logins.ask(request);

  /// The sign-in dialog was answered ([login]) or cancelled (null).
  void answerRemoteLogin(RemoteLogin? login) => _logins.answer(login);

  /// The picture the artwork window shows and what it is titled.
  ({String title, ImageProvider image})? artwork;

  /// Shows [image] in the artwork window, opening it, or putting it in the
  /// one that is open. The Album Art window is not touched.
  void showArtwork(String title, ImageProvider image) {
    artwork = (title: title, image: image);
    _dialogs.open(AmpedDialog.artwork);
    // The window takes the picture's shape once its size is known.
    _artworkStream?.removeListener(_artworkListener!);
    final stream = _artworkStream = image.resolve(ImageConfiguration.empty);
    final listener = _artworkListener = ImageStreamListener(
      (info, _) {
        if (!identical(artwork?.image, image)) return;
        _dialogs.keepShape(
          AmpedDialog.artwork,
          info.image.width / info.image.height,
        );
      },
      onError: (error, stackTrace) {},
    );
    stream.addListener(listener);
  }

  ImageStream? _artworkStream;
  ImageStreamListener? _artworkListener;

  /// What the resume dialog asks, while it is open.
  ({String title, Duration position})? resumeRequest;
  Completer<bool>? _resumeAnswer;

  /// Asks whether to continue the episode [title] at [position]; false when
  /// it should start over, which is also what closing the window means.
  Future<bool> promptResume(String title, Duration position) {
    final answer = _resumeAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(false);
    final next = _resumeAnswer = Completer<bool>();
    resumeRequest = (title: title, position: position);
    if (_dialogs.windows.containsKey(AmpedDialog.resume)) {
      _dialogs.close(AmpedDialog.resume);
    }
    _dialogs.open(AmpedDialog.resume);
    return next.future;
  }

  /// The resume dialog was answered: [resume] or start over.
  void answerResume({required bool resume}) {
    final answer = _resumeAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(resume);
    if (_dialogs.windows.containsKey(AmpedDialog.resume)) {
      _dialogs.close(AmpedDialog.resume);
    }
  }

  /// What the clear-library confirmation asks, while it is open.
  ({bool watchFolders})? clearLibraryRequest;
  Completer<bool>? _clearLibraryAnswer;

  /// The licenses of what Amped is built with, in a window of their own.
  void showLicenses() => _dialogs.open(AmpedDialog.licenses);

  /// Asks whether to remove every track from the library; false when it
  /// should be kept, which is also what closing the window means.
  /// [watchFolders] says whether the library watches folders, whose tracks
  /// come back when those folders are next scanned.
  Future<bool> promptClearLibrary({required bool watchFolders}) {
    final answer = _clearLibraryAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(false);
    final next = _clearLibraryAnswer = Completer<bool>();
    clearLibraryRequest = (watchFolders: watchFolders);
    if (_dialogs.windows.containsKey(AmpedDialog.clearLibrary)) {
      _dialogs.close(AmpedDialog.clearLibrary);
    }
    _dialogs.open(AmpedDialog.clearLibrary);
    return next.future;
  }

  /// The clear-library confirmation was answered: [clear] or keep the
  /// library.
  void answerClearLibrary({required bool clear}) {
    final answer = _clearLibraryAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(clear);
    if (_dialogs.windows.containsKey(AmpedDialog.clearLibrary)) {
      _dialogs.close(AmpedDialog.clearLibrary);
    }
  }

  /// What the restore warning is about, while it is open.
  ({String details})? restoreBackupRequest;
  Completer<bool>? _restoreBackupAnswer;

  /// Asks whether to overwrite the setup with the backup [details] describes;
  /// false when not, which is also what closing the window means.
  Future<bool> promptRestoreBackup(String details) {
    final answer = _restoreBackupAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(false);
    final next = _restoreBackupAnswer = Completer<bool>();
    restoreBackupRequest = (details: details);
    if (_dialogs.windows.containsKey(AmpedDialog.restoreBackup)) {
      _dialogs.close(AmpedDialog.restoreBackup);
    }
    _dialogs.open(AmpedDialog.restoreBackup);
    return next.future;
  }

  /// The restore warning was answered.
  void answerRestoreBackup({required bool restore}) {
    final answer = _restoreBackupAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(restore);
    if (_dialogs.windows.containsKey(AmpedDialog.restoreBackup)) {
      _dialogs.close(AmpedDialog.restoreBackup);
    }
  }

  /// What the restore result window says, while it is open.
  RestoreNotice? restoreNotice;

  Future<void> showRestoreNotice(RestoreNotice notice) async {
    restoreNotice = notice;
    if (_dialogs.windows.containsKey(AmpedDialog.restoreResult)) {
      _dialogs.close(AmpedDialog.restoreResult);
    }
    _dialogs.open(AmpedDialog.restoreResult);
  }

  void closeRestoreNotice() {
    if (_dialogs.windows.containsKey(AmpedDialog.restoreResult)) {
      _dialogs.close(AmpedDialog.restoreResult);
    }
  }

  /// What the add-podcast dialog was opened for, while it is open: the
  /// podcast to subscribe to at once, or none to search for one.
  ({PodcastSearchResult? initial})? addPodcastRequest;

  /// Opens the dialog that searches for podcasts and subscribes to them, or
  /// that subscribes to [initial], a podcast the library's search found.
  void showAddPodcast({PodcastSearchResult? initial}) {
    addPodcastRequest = (initial: initial);
    if (_dialogs.windows.containsKey(AmpedDialog.addPodcast)) {
      _dialogs.close(AmpedDialog.addPodcast);
    }
    _dialogs.open(AmpedDialog.addPodcast);
  }

  /// Opens the picker of the skins in a bundle just added. One already open
  /// shows the new bundle by itself.
  void showSkinBundle() {
    if (!_dialogs.windows.containsKey(AmpedDialog.skinBundle)) {
      _dialogs.open(AmpedDialog.skinBundle);
    }
  }

  /// The server's podcast the unsubscribe dialog asks about.
  ServerPodcast? unsubscribeRequest;

  void showUnsubscribe(ServerPodcast podcast) {
    unsubscribeRequest = podcast;
    if (_dialogs.windows.containsKey(AmpedDialog.unsubscribe)) {
      _dialogs.close(AmpedDialog.unsubscribe);
    }
    _dialogs.open(AmpedDialog.unsubscribe);
  }

  /// What the remove-source confirmation asks, while it is open.
  ({String question})? removeSourceRequest;
  Completer<bool>? _removeSourceAnswer;

  /// Asks [question] about removing a remote source; false when it should
  /// stay, which is also what closing the window means.
  Future<bool> promptRemoveSource({required String question}) {
    final answer = _removeSourceAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(false);
    final next = _removeSourceAnswer = Completer<bool>();
    removeSourceRequest = (question: question);
    if (_dialogs.windows.containsKey(AmpedDialog.removeSource)) {
      _dialogs.close(AmpedDialog.removeSource);
    }
    _dialogs.open(AmpedDialog.removeSource);
    return next.future;
  }

  /// The remove-source confirmation was answered: [remove] the source or
  /// keep it.
  void answerRemoveSource({required bool remove}) {
    final answer = _removeSourceAnswer;
    if (answer != null && !answer.isCompleted) answer.complete(remove);
    if (_dialogs.windows.containsKey(AmpedDialog.removeSource)) {
      _dialogs.close(AmpedDialog.removeSource);
    }
  }

  /// Whether the issue page opened, for the bug report dialog.
  bool bugReportOpened = false;

  /// Opens the issue page for a bug report and tells in a dialog that the log
  /// is on the clipboard.
  Future<void> reportBug({required String locale, SkinReport? skin}) async {
    bugReportOpened = await BugReport.openForApp(locale: locale, skin: skin);
    if (_dialogs.windows.containsKey(AmpedDialog.bugReport)) {
      _dialogs.close(AmpedDialog.bugReport);
    }
    _dialogs.open(AmpedDialog.bugReport);
  }

  /// Opens the update dialog, or opens it again for a newer release.
  void showUpdate() {
    closeUpdate();
    _dialogs.open(AmpedDialog.update);
  }

  /// The Bloc of the disc the Rip dialog is about.
  RipBloc? ripBloc;

  /// What that disc is called.
  String ripTitle = "";

  /// Opens the Rip dialog on [bloc], or opens it again for another disc.
  void showRip(RipBloc bloc, String title) {
    closeRip();
    ripBloc = bloc;
    ripTitle = title;
    _dialogs.open(AmpedDialog.ripDisc);
  }

  /// Closes the Rip dialog; what it was doing stops with it.
  void closeRip() {
    ripDismissed();
    if (_dialogs.windows.containsKey(AmpedDialog.ripDisc)) {
      _dialogs.close(AmpedDialog.ripDisc);
    }
  }

  /// The Rip dialog's window went away: a rip that was running is stopped.
  void ripDismissed() {
    final bloc = ripBloc;
    ripBloc = null;
    if (bloc == null) return;
    bloc.add(const RipStopped());
    unawaited(bloc.close());
  }

  /// The disc the Edit disc metadata dialog is about, and the tracks of it that
  /// it edits (null for the whole disc).
  AudioDisc? editedDisc;
  Set<int>? editedTracks;

  /// Opens the dialog that edits [disc], or some [tracks] of it.
  void showEditDisc(AudioDisc disc, {Set<int>? tracks}) {
    closeEditDisc();
    editedDisc = disc;
    editedTracks = tracks;
    _dialogs.open(AmpedDialog.editDisc);
  }

  /// Closes the Edit disc metadata dialog.
  void closeEditDisc() {
    editedDisc = null;
    editedTracks = null;
    if (_dialogs.windows.containsKey(AmpedDialog.editDisc)) {
      _dialogs.close(AmpedDialog.editDisc);
    }
  }

  /// Opens a web address from the release notes in the browser.
  void openLink(Uri url) => unawaited(launchUrl(url));

  void closeUpdate() {
    if (_dialogs.windows.containsKey(AmpedDialog.update)) {
      _dialogs.close(AmpedDialog.update);
    }
  }

  /// The files the Edit Item Metadata dialog edits.
  List<String> editMetadataPaths = const [];

  /// Playlist > Edit metadata for selection... (Shift+E,
  /// `ID_PE_EDIT_SEL`): edits the selected files' tags together. URLs are
  /// left out.
  void showEditMetadata() {
    final playlist = player.playlist;
    final entries = playlist.entries;
    showEditMetadataFor([
      for (final i in playlist.selected.toList()..sort())
        if (i < entries.length && !entries[i].isUrl) entries[i].location,
    ]);
  }

  /// Opens the Edit Item Metadata dialog on the files at [paths].
  void showEditMetadataFor(List<String> paths) {
    if (paths.isEmpty) return;
    // A new selection replaces what an open dialog is editing.
    if (_dialogs.windows.containsKey(AmpedDialog.editMetadata)) {
      _dialogs.close(AmpedDialog.editMetadata);
    }
    editMetadataPaths = paths;
    _dialogs.open(AmpedDialog.editMetadata);
  }
}
