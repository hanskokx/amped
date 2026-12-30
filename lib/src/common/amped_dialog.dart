/// The key of a dialog window (native frame, or drawn in the skin). Keys are
/// open: a feature makes its own and registers how it is shown (its size, title
/// and contents) in the `DialogRegistry`, and nothing else needs to know it.
/// The ones below are the app's own.
final class AmpedDialog {
  const AmpedDialog(this.name);

  /// What the dialog is called, also what its last place is saved under.
  final String name;

  static const presets = AmpedDialog("presets");
  static const preferences = AmpedDialog("preferences");
  static const about = AmpedDialog("about");

  /// The licenses of what Amped is built with, from the About panel.
  static const licenses = AmpedDialog("licenses");
  static const vis = AmpedDialog("vis");

  /// The playing video, filling the screen.
  static const video = AmpedDialog("video");

  /// The visualizer studio: a preset's code beside it running.
  static const visStudio = AmpedDialog("visStudio");

  /// The skin studio, on the desktop.
  static const skinStudio = AmpedDialog("skinStudio");

  /// File Info (Alt+3), `IDD_FILEINFO`.
  static const fileInfo = AmpedDialog("fileInfo");

  /// What is known of items that are no files: tracks and episodes of a
  /// media source, and streams.
  static const itemInfo = AmpedDialog("itemInfo");

  /// Edit metadata for selection (Shift+E), `IDD_EDIT_INFO`.
  static const editMetadata = AmpedDialog("editMetadata");

  /// The name and password of a network share.
  static const remoteLogin = AmpedDialog("remoteLogin");

  /// Whether to continue an episode where it was left off.
  static const resume = AmpedDialog("resume");

  /// Whether to remove every track from the library.
  static const clearLibrary = AmpedDialog("clearLibrary");

  /// Whether to overwrite the setup with a backup.
  static const restoreBackup = AmpedDialog("restoreBackup");

  /// What a backup or a restore has to say.
  static const restoreResult = AmpedDialog("restoreResult");

  /// Searching for podcasts and subscribing to them, from the Media
  /// Library's plus button, or to the one picked from its search results.
  static const addPodcast = AmpedDialog("addPodcast");

  /// Whether to remove a remote source (a server) from the library.
  static const removeSource = AmpedDialog("removeSource");
  static const unsubscribe = AmpedDialog("unsubscribe");

  /// Where the log went after Report a bug in the Help menu.
  static const bugReport = AmpedDialog("bugReport");

  /// What to do after a start that didn't finish.
  static const startupRecovery = AmpedDialog("startupRecovery");

  /// Whether to bring back the playlist changes that the last run did not
  /// save.
  static const recoverPlaylist = AmpedDialog("recoverPlaylist");

  /// Copying an audio CD to MP3 files.
  static const ripDisc = AmpedDialog("ripDisc");

  /// Editing the album, artist and track names of an audio CD.
  static const editDisc = AmpedDialog("editDisc");

  /// A new release of Amped, with its release notes.
  static const update = AmpedDialog("update");

  /// A picture from the Media Library, in a window like the Album Art
  /// window's but of its own.
  static const artwork = AmpedDialog("artwork");

  /// The Radio explorer: browse the directory and play a station.
  static const radio = AmpedDialog("radio");

  /// The skins of a bundle just added, to pick one from.
  static const skinBundle = AmpedDialog("skinBundle");

  /// Jump to file (J): searches the playlist.
  static const searchPlaylist = AmpedDialog("searchPlaylist");

  @override
  String toString() => "AmpedDialog($name)";
}
