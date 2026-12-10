import "dart:ui";

/// The non-skinned dialog windows (native frame).
enum AmpedDialog {
  presets(Size(275, 190)),

  /// Wide enough for Skins > Installed: beside the page tree (200) and the
  /// skin preview (300), the list needs room for a skin's name while its
  /// removal is being confirmed.
  preferences(Size(860, 560)),

  /// Tall enough for its tabs and the bug report's note: it can't be
  /// resized.
  about(Size(400, 520)),
  vis(Size(640, 480)),

  /// The playing video, filling the screen.
  video(Size(640, 480)),

  /// The visualizer studio: a preset's code beside it running.
  visStudio(Size(1100, 720)),

  /// File Info (Alt+3), `IDD_FILEINFO`.
  fileInfo(Size(600, 440)),

  /// Edit metadata for selection (Shift+E), `IDD_EDIT_INFO`.
  editMetadata(Size(520, 600)),

  /// The name and password of a network share.
  remoteLogin(Size(440, 300)),

  /// Whether to continue an episode where it was left off.
  resume(Size(420, 170)),

  /// Where the log went after Report a bug in the Help menu.
  bugReport(Size(420, 200)),

  /// What to do after a start that didn't finish.
  startupRecovery(Size(600, 260)),

  /// A new release of Amped, with its release notes. Its width fits the
  /// notes as the changelog wraps them, at 80 columns (up to 568 pixels in
  /// the macOS font), with the padding and the scrollbar beside them: it
  /// can't be resized.
  update(Size(620, 520)),

  /// A picture from the Media Library, in a window like the Album Art
  /// window's but of its own. Drawn in the skin.
  artwork(Size(300, 320)),

  /// Jump to file (J): searches the playlist. Drawn in the skin.
  searchPlaylist(Size(275, 190));

  const AmpedDialog(this.size);

  /// Whether the dialog is drawn in the skin, frame and all, in a window
  /// with no frame of its own.
  bool get skinned =>
      this == presets || this == searchPlaylist || this == artwork;

  final Size size;

  /// Whether the user can resize the window. One that can't always opens at
  /// [size].
  bool get resizable => this != about && this != update && this != bugReport;

  /// The least size the user can resize the window to, for the dialogs
  /// whose layouts stop fitting below it; null where any size will do.
  Size? get minSize => switch (this) {
    preferences || fileInfo || editMetadata => size,
    visStudio => const Size(1000, 600),
    _ => null,
  };
}
