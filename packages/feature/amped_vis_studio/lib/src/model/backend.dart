import "dart:async";

import "package:amped_preset/amped_preset.dart" show SharedPreset;
import "package:amped_shared_ui/design.dart" show StudioCheck;
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

import "../audio/audio.dart";
import "../preview/renderer.dart";
import "controller.dart";
import "document.dart";

export "package:amped_shared_ui/design.dart" show StudioCheck;

/// What a studio is, where it runs: the website's, which keeps a draft in
/// the browser, or a window of the app, which edits the app's presets.
class StudioFeatures {
  const StudioFeatures({
    this.tabs = false,
    this.expandable = true,
    this.startExpanded = false,
    this.download = true,
    this.draftNotice = true,
    this.saveLabel = "Save in this browser",
    this.presetsLabel = "Built-in presets",
    this.openLabel = "Open file…",
    this.soundHint =
        "Your files and sound stay in your browser. A share link sends its "
        "preset to this website.",
    this.dropHint = "A preset (.ampvis) to edit, or an audio file to play it.",
    this.dropTitle = "Drop to open",
    this.askBeforeReplacing = true,
    this.trackSettings = false,
    this.reducedMotionPauses = true,
    this.soundFiles = true,
    this.soundPanel = true,
    this.openInApp = false,
    this.share = false,
  });

  /// A tab for each document, instead of the one the page has.
  final bool tabs;

  /// A button that makes the studio fill the page.
  final bool expandable;

  /// Whether the studio starts in the layout that fills the page.
  final bool startExpanded;

  /// Whether the document can be downloaded.
  final bool download;

  /// Whether the studio says that the browser keeps a draft, and what it
  /// does when the draft is changed elsewhere.
  final bool draftNotice;

  final String saveLabel;
  final String presetsLabel;
  final String openLabel;
  final String soundHint;
  final String dropHint;
  final String dropTitle;

  /// Whether opening a document over unsaved changes asks first. With tabs,
  /// nothing is replaced.
  final bool askBeforeReplacing;

  /// Whether the settings count as unsaved changes of a document.
  final bool trackSettings;

  /// Whether the preview starts paused for those who ask for less motion.
  final bool reducedMotionPauses;

  /// Whether the user can bring a sound file to play the preview with.
  final bool soundFiles;

  /// Whether the studio has a panel to choose the sound. Without, the
  /// preview uses what the host gives it.
  final bool soundPanel;

  /// Whether the studio offers to open the document in the app.
  final bool openInApp;

  /// Whether the studio offers a link to the document.
  final bool share;
}

/// What came of making a link to a document.
enum StudioShare {
  /// The link is on the clipboard.
  copied,

  /// The clipboard refused: the link is in the page's address instead.
  inAddressBar,

  failed,
}

/// What came of an attempt to open a document in the app.
enum StudioAppOpen {
  /// The app took the whole document.
  opened,

  /// The app opened, but the document was too large to send with the link.
  openedWithoutDocument,

  /// Nothing answered: the app may not be installed.
  unavailable,
}

/// A preset the menu offers.
class StudioPresetItem {
  const StudioPresetItem({required this.id, required this.name});

  final String id;
  final String name;
}

/// A heading and the presets under it. A group of [title] null needs no
/// heading.
class StudioPresetGroup {
  const StudioPresetGroup(this.items, {this.title});

  final String? title;
  final List<StudioPresetItem> items;
}

/// A file that was chosen or dropped, as the studio reads it.
class StudioFile {
  const StudioFile({
    required this.name,
    required this.size,
    required this.read,
    this.path,
    this.isAudio = false,
    this.values = const {},
  });

  final String name;
  final int size;

  /// Where it is on disk, where it is.
  final String? path;

  /// Whether it is a sound, going by what the platform says it is.
  final bool isAudio;

  /// The settings it came with, where it came from a link.
  final Map<String, int> values;

  /// Its bytes.
  final Future<Uint8List> Function() read;
}

/// Everything the studio needs of the place it runs in.
abstract class StudioBackend {
  StudioFeatures get features;

  /// The document the studio opens with, or null for one that starts with
  /// none and opens them as it is asked.
  StudioDocument? initialDocument();

  /// A notice for when the studio starts, such as the restoring of a draft.
  String? get startNotice => null;

  /// The presets the menu lists.
  List<StudioPresetGroup> get presets;

  /// How [item] stands to [document]: the menu marks it.
  StudioCheck check(StudioPresetItem item, StudioDocument? document) =>
      StudioCheck.none;

  /// A document of [item]'s preset, or null when it can't be had.
  FutureOr<StudioDocument?> open(StudioPresetItem item);

  /// A document of [file], which is a preset. Null when it can't be read.
  FutureOr<StudioDocument?> openFile(StudioFile file) async {
    final bytes = await file.read();
    final text = String.fromCharCodes(bytes);
    return StudioDocument(source: text, label: file.name, file: file.name);
  }

  /// Lets the user pick a preset file, or null when none was.
  Future<StudioFile?> pickPreset();

  /// Lets the user pick a sound, or null when none was.
  Future<StudioFile?> pickSound();

  /// Whether the document has anything [save] would keep.
  bool canSave(StudioDocument document);

  /// Keeps [document]: returns whether it did.
  Future<bool> save(StudioDocument document);

  /// Why the latest [save] failed, where the host knows.
  String? get saveProblem => null;

  /// Whether [save] keeps documents somewhere that can't be trusted.
  bool get keepsWork => true;

  /// Opens [document] in the app, if it is there.
  Future<StudioAppOpen> openInApp(StudioDocument document) async =>
      StudioAppOpen.unavailable;

  /// Makes a link that opens [document], and gives it to the user.
  Future<StudioShare> share(StudioDocument document) async =>
      StudioShare.failed;

  /// The preset of the link the studio was started with, if any.
  SharedPreset? get initialLink => null;

  /// Presets that arrive by link later. A link that can't be read is an error.
  Stream<SharedPreset> get links => const Stream.empty();

  /// Gives the user a copy of [document].
  Future<void> download(StudioDocument document) async {}

  /// What a document's change means to the host: called after each change.
  void changed(StudioDocument document) {}

  /// A document went away.
  void closed(StudioDocument document) {}

  /// The sound the previews are fed.
  StudioAudio createAudio();

  /// Draws the pictures of one preview.
  PreviewRenderer createRenderer();

  /// The language's reference, as Markdown.
  Future<String> loadReference() =>
      rootBundle.loadString("packages/amped_preset/doc/preset-language.md");

  /// Opens [uri] outside the studio.
  void openLink(Uri uri) {}

  /// The studio is expanded, or not: the host may make room.
  void expandedChanged({required bool expanded}) {}

  /// Where the studio sits in its page when it is not filling the window, in
  /// the window's coordinates, as it was when it last filled it. The studio
  /// lays itself out there while it is leaving the full window, so that
  /// nothing moves when the page takes it back. Null where it has no page.
  Rect? get restingRect => null;

  /// Makes the whole window full of the studio, or not, where the host can.
  /// Returns whether it did.
  Future<bool> setFullscreen({required bool fullscreen}) async => false;

  /// The part of the studio's view that is in front of the user, where the
  /// view is taller than the window it is shown in; null when the view is
  /// all of it. Drawers, dialogs and toasts keep to it.
  ValueListenable<Rect?> get viewport => const _Whole();

  /// The width below which the studio stacks its parts, and can't fill the
  /// window.
  double get narrowBelow => 900;

  /// How tall the studio's content is, when the view is sized to it.
  void contentHeightChanged(double height) {}

  /// Told when the window leaves fullscreen of its own accord.
  Stream<bool> get fullscreenChanges => const Stream.empty();

  /// Whether the user prefers little motion.
  bool get prefersReducedMotion => false;

  /// Files dropped on the window.
  Stream<StudioFile> get drops => const Stream.empty();

  /// Whether a file is being dragged over the window.
  Stream<bool> get dragging => const Stream.empty();

  /// Told when what the studio keeps was changed elsewhere, as when a draft
  /// is saved by another tab.
  Stream<void> get keptElsewhere => const Stream.empty();

  /// Whether leaving the page would lose work, to be asked about.
  bool get guardsLeaving => false;

  /// The wrapping of long lines the user chose last.
  bool get wrapLines => false;
  set wrapLines(bool value) {}

  /// Called once, when a controller takes the backend: it may look at the
  /// controller's documents from then on.
  void attach(StudioController controller) {}

  /// The user decided about what the studio keeps, which was changed
  /// elsewhere: to keep this one's, or to take the other's.
  void resolveElsewhere({required bool keepMine}) {}

  void dispose() {}
}

class _Whole implements ValueListenable<Rect?> {
  const _Whole();

  @override
  Rect? get value => null;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
