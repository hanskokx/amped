import "dart:async";
import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";

/// A modern skin loaded to be looked at, and what gives it up.
class SkinRender {
  SkinRender(this.controller, {this.onDispose});

  final WasabiSkinPreviewController controller;
  final Future<void> Function()? onDispose;

  void dispose() {
    controller.dispose();
    unawaited(onDispose?.call());
  }
}

/// What the studio asks of the place it is shown in: the app saves a project
/// where it came from and hands an exported archive to the person.
abstract interface class SkinStudioHost {
  /// The settings, for where the studio's toolbars and panels are and which
  /// skins it had lately.
  KeyValueStore get store;

  /// Whether the studio's window is the active one.
  bool get isFront;

  /// Whether [showMenus] puts the menus in the system's menu bar.
  bool get hasSystemMenus;

  /// Shows [menus] there while the studio's window is in front; null takes
  /// them away.
  void showMenus(List<MenuStripMenu>? menus);

  /// Asks the person for a skin to open and shows it in the studio. The name
  /// of the one picked when it could not be opened, else null.
  Future<String?> open();

  /// Opens a skin from a folder the person picks, and answers as [open] does.
  Future<String?> openFolder();

  /// Opens the skin at [path], after asking about changes that are not saved,
  /// and answers as [open] does.
  Future<String?> openPath(String path);

  /// Whether there is still a file or folder at [path].
  Future<bool> isThere(String path);

  /// Leaves the skin for the start page, after asking about changes that are
  /// not saved.
  Future<void> close();

  /// Starts a new skin of [kind] in the studio.
  void create(SkinKind kind);

  /// Puts [project] on in the player to see it work, without choosing it.
  Future<void> preview(
    SkinProject project, {
    void Function(String folder)? onFolder,
  });

  /// Runs the scripts of the modern skin [project] without putting it on, in
  /// place of those already running.
  Future<void> runScripts(
    SkinProject project, {
    void Function(String folder)? onFolder,
  });

  /// Ends what [runScripts] started.
  Future<void> stopScripts();

  /// The modern skin [project] loaded to be drawn in the studio, or null
  /// where it cannot be.
  Future<SkinRender?> render(SkinProject project);

  /// Puts the player's own skin back.
  Future<void> stopPreview();

  /// Shows [project], one that is in no file yet, in the studio in place of
  /// the present one, after asking about changes that are not saved.
  Future<void> adopt(SkinProject project);

  /// The bytes of the `.png` and `.gif` files the user picks, in the order
  /// picked; none when they cancel.
  Future<List<Uint8List>> pickImages();

  /// The picture the user picks to be placed in the one being drawn, with its
  /// name; null when they cancel.
  Future<(String, Uint8List)?> pickPicture();

  /// The `.cur` or `.ani` file the user picks, with its name; null when they
  /// cancel.
  Future<(String, Uint8List)?> pickCursor();

  /// The `.ttf` and `.otf` files the user picks, with their names; none when
  /// they cancel.
  Future<List<(String, Uint8List)>> pickFonts();

  /// Saves the project file, asking where when it has none. False when that
  /// was cancelled.
  Future<bool> save(SkinStudioFile file);

  /// Offers the person the packed skin [bytes] as a file named [fileName];
  /// false where they gave up.
  Future<bool> export(Uint8List bytes, String fileName);

  /// Writes the project file again if there is one; never asks where.
  Future<void> keep(SkinStudioFile file);
}
