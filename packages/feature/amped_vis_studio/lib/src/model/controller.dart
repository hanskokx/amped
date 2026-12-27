import "dart:async";
import "dart:convert";

import "package:amped_preset/amped_preset.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart" show GlobalKey, Rect;

import "../audio/audio.dart";
import "backend.dart";
import "document.dart";
import "session.dart";
import "share_link.dart";
import "toast.dart";

/// The studio: its documents, one in front, and what is around them (the
/// toasts, the questions, the drawers).
class StudioController extends ChangeNotifier {
  StudioController({required this.backend, this.onEmpty})
    : audio = backend.createAudio() {
    features = backend.features;
    expanded = features.startExpanded;
    backend.attach(this);
    _listen();
    _start(backend.initialDocument(), backend.initialLink);
    final notice = backend.startNotice;
    if (notice != null) {
      toast(ToastKind.info, "Draft restored", notice);
    }
  }

  final StudioBackend backend;
  final StudioAudio audio;
  late final StudioFeatures features;

  /// Called when the last tab was closed.
  final VoidCallback? onEmpty;

  /// The open documents, in the order of the tabs.
  final List<StudioSession> sessions = [];

  int _active = -1;

  StudioSession? get active =>
      _active >= 0 && _active < sessions.length ? sessions[_active] : null;

  int get activeIndex => _active;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _disposed = false;

  bool get reducedMotion => backend.prefersReducedMotion;

  // What is around the documents.

  /// Whether long lines of code wrap, as the user chose last.
  bool get wrapLines => backend.wrapLines;

  void setWrapLines(bool value) {
    backend.wrapLines = value;
    notifyListeners();
  }

  /// The studio fills the window, with the sound and the settings in a
  /// drawer.
  bool expanded = false;
  bool drawerOpen = false;

  /// The language's reference is open.
  bool referenceOpen = false;

  /// The preview fills the window.
  bool maximized = false;

  /// Whether the view is wide enough for the parts to sit side by side, as
  /// the layout last found it.
  bool wide = true;

  /// How tall the user made the preview's screen, or null for the picture's
  /// own proportions.
  double? stageHeight;

  /// The editor's share of the width, where the studio fills the window.
  double editorShare = 0.55;

  void setStageHeight(double? value) {
    stageHeight = value;
    notifyListeners();
  }

  void setEditorShare(double value) {
    editorShare = value.clamp(0.25, 0.75);
    notifyListeners();
  }

  /// Counts the changes of layout, which parts of the studio travel
  /// through, and where each part was last seen.
  int morphGeneration = 0;
  final Map<String, Rect> morphRects = {};
  final Map<(StudioSession, String), GlobalKey> _morphKeys = {};

  /// The key of [id] of [session], the same in every layout.
  GlobalKey morphKey(StudioSession session, String id) =>
      _morphKeys.putIfAbsent((session, id), GlobalKey.new);

  /// A file is being dragged over the window.
  bool dropping = false;

  /// What the studio kept was changed elsewhere, and this one has stopped
  /// keeping it until the user says.
  bool keptElsewhere = false;

  /// The studio couldn't keep the work.
  bool notKept = false;

  /// The words of a question being asked, and where its answer goes.
  StudioQuestion? question;
  Completer<String>? _answer;

  final List<StudioToast> toasts = [];

  void _listen() {
    _subscriptions
      ..add(
        backend.links.listen(
          (shared) => unawaited(openShared(shared)),
          onError: (Object _) => toast(
            ToastKind.error,
            "Can’t open that link",
            "It is damaged or cut short. Ask for it again.",
          ),
        ),
      )
      ..add(
        backend.drops.listen((file) => unawaited(dropped(file))),
      )
      ..add(
        backend.dragging.listen((on) {
          dropping = on;
          notifyListeners();
        }),
      )
      ..add(
        backend.keptElsewhere.listen((_) {
          keptElsewhere = true;
          notifyListeners();
        }),
      )
      ..add(
        backend.fullscreenChanges.listen((on) {
          if (!on && maximized) {
            maximized = false;
            notifyListeners();
          }
        }),
      );
  }

  // Documents.

  /// Opens what the studio starts with. A link's preset is shown straight
  /// away, unless that would drop unsaved work.
  void _start(StudioDocument? kept, SharedPreset? link) {
    if (link == null) {
      if (kept != null) _add(kept);
      return;
    }
    if (kept != null && kept.unsaved) {
      _add(kept);
      unawaited(openShared(link));
      return;
    }
    final document = _documentOfLink(link);
    if (kept != null) {
      document.sampleTitle = kept.sampleTitle;
      kept.dispose();
    }
    final session = _add(document);
    // What is opened takes the place of what the browser had kept.
    unawaited(save(session, quiet: true));
    _sharedOpened(document);
    unawaited(_handToApp(document));
  }

  StudioSession _add(StudioDocument document, {int? at}) {
    final session = StudioSession(this, document);
    if (at == null) {
      sessions.add(session);
      _select(sessions.length - 1);
    } else {
      sessions[at].dispose();
      backend.closed(sessions[at].document);
      sessions[at] = session;
      _select(at);
    }
    return session;
  }

  void _select(int index) {
    _active = index;
    for (var i = 0; i < sessions.length; i++) {
      sessions[i].setActive(value: i == index);
    }
    notifyListeners();
  }

  void select(int index) {
    if (index == _active || index < 0 || index >= sessions.length) return;
    _select(index);
    // What the tab left off at.
    audio.setPaused(sessions[index].paused);
  }

  /// Opens [item]'s preset: in a tab of its own, or the one that has it.
  Future<void> openPreset(StudioPresetItem item) async {
    if (features.tabs) {
      final open = sessions.indexWhere(
        (s) => backend.check(item, s.document) != StudioCheck.none,
      );
      if (open >= 0) return select(open);
    }
    final document = await backend.open(item);
    if (document == null || _disposed) return;
    await openDocument(document);
  }

  static StudioDocument _documentOfLink(SharedPreset shared) {
    final document = StudioDocument(
      source: shared.source,
      label: "Shared preset",
      values: Map.of(shared.values),
    );
    // Its name is cleaned as a typed one is.
    final file = shared.file;
    if (file == null || !document.rename(file)) {
      document.label = "${document.stem}.${Preset.extension}";
    }
    return document;
  }

  /// Opens the preset a link brought, here and, where it answers, in the app.
  Future<void> openShared(SharedPreset shared) async {
    final document = _documentOfLink(shared);
    final handed = _handToApp(document);
    await openDocument(document);
    if (active?.document == document) _sharedOpened(document);
    await handed;
  }

  void _sharedOpened(StudioDocument document) => toast(
    ToastKind.info,
    "Shared preset opened",
    "${document.title} came with the link.",
  );

  /// Sends [document] to the app, where there may be one to take it.
  Future<void> _handToApp(StudioDocument document) async {
    if (!features.openInApp) return;
    if (await backend.openInApp(document) != StudioAppOpen.opened) return;
    if (_disposed) return;
    toast(
      ToastKind.info,
      "Also opened in Amped",
      "${document.title} is in Amped’s studio too.",
    );
  }

  /// Makes a link to [session]'s document, and says where it is.
  Future<void> share(StudioSession session) async {
    switch (await backend.share(session.document)) {
      case StudioShare.copied:
        toast(
          ToastKind.success,
          "Link copied",
          "Anyone with it can open this preset.",
        );
      case StudioShare.inAddressBar:
        toast(
          ToastKind.info,
          "Link ready",
          "This browser wouldn’t copy it. Copy it from the address bar.",
        );
      case StudioShare.failed:
        toast(
          ToastKind.error,
          "Can’t make a link",
          "Download the preset and share the file instead.",
        );
    }
  }

  /// Lets the user pick a preset file, and opens it.
  Future<void> chooseFile() async {
    final file = await backend.pickPreset();
    if (file != null) await openFile(file);
  }

  /// Opens the preset in [file], once it is known to be one.
  Future<void> openFile(StudioFile file) async {
    if (!Preset.isPresetFile(file.name)) {
      toast(
        ToastKind.error,
        "Can’t open that file",
        "${file.name} isn’t a preset file. They end in .ampvis.",
      );
      return;
    }
    if (file.size > Preset.maxBytes) {
      toast(
        ToastKind.error,
        "That file is too big",
        "${file.name} is over 64 KiB, the most a preset can be.",
      );
      return;
    }
    final StudioDocument? document;
    try {
      // A preset with mistakes opens too: here they can be put right.
      document = await backend.openFile(file);
    } on Object {
      toast(
        ToastKind.error,
        "Can’t read that file",
        "${file.name} couldn’t be read as UTF-8 text.",
      );
      return;
    }
    if (document == null || _disposed) return;
    await openDocument(document);
  }

  /// Something was dropped on the window: a preset to edit or a sound to
  /// play.
  Future<void> dropped(StudioFile file) async {
    if (Preset.isPresetFile(file.name)) return openFile(file);
    if (features.soundFiles &&
        (file.isAudio || _audioName.hasMatch(file.name.toLowerCase()))) {
      return openSound(file);
    }
    toast(
      ToastKind.error,
      "Can’t open that file",
      "${file.name} is neither a preset (.ampvis) nor an audio "
          "file.",
    );
  }

  static final RegExp _audioName = RegExp(
    r"\.(mp3|flac|ogg|oga|opus|wav|m4a|aac|webm)$",
  );

  /// Puts [document] in front: in a tab of its own, or in place of the one
  /// that was, which asks first when that drops work.
  Future<void> openDocument(StudioDocument document) async {
    if (features.tabs) {
      _add(document);
      return;
    }
    final current = active;
    if (current != null &&
        features.askBeforeReplacing &&
        current.document.unsaved) {
      // One question at a time: a file dropped meanwhile is left alone.
      if (question != null) return;
      final answer = await ask(
        StudioQuestion(
          title: "Keep your changes?",
          body:
              "${current.document.label} has changes you haven’t saved. "
              "Opening ${document.label} replaces them, along with the copy "
              "this browser keeps.",
          choices: const [
            StudioChoice("download", "Download them, then open"),
            StudioChoice("discard", "Discard them and open"),
            StudioChoice("cancel", "Cancel", focused: true),
          ],
        ),
      );
      switch (answer) {
        case "download":
          await backend.download(current.document);
          current.document.markSaved();
        case "discard":
          break;
        default:
          return;
      }
    }
    if (current == null) {
      _add(document);
      return;
    }
    document.sampleTitle = current.document.sampleTitle;
    final index = sessions.indexOf(current);
    final fresh = _add(document, at: index)..forgetSpeed();
    // What is opened takes the place of what the browser had kept.
    await save(fresh, quiet: true);
  }

  // Sound.

  /// Lets the user pick a sound, and plays it.
  Future<void> chooseSound() async {
    final file = await backend.pickSound();
    if (file != null) await openSound(file);
  }

  String soundNote = "";
  bool _soundNoteSet = false;

  Future<void> openSound(StudioFile file) async {
    if (file.size > 100 * 1024 * 1024) {
      _setSoundNote("${file.name} is over 100 MB, too large to decode here.");
      return;
    }
    _setSoundNote("Reading ${file.name}…");
    try {
      await audio.loadFile(file.name, await file.read());
    } on Object {
      _setSoundNote("This browser couldn’t decode ${file.name}.");
      return;
    }
    active?.songStart = active?.time ?? 0;
    _soundNoteSet = false;
    notifyListeners();
  }

  Future<void> useMicrophone() async {
    _setSoundNote("Waiting for your permission to use the microphone…");
    try {
      await audio.useMicrophone();
      _soundNoteSet = false;
      notifyListeners();
    } on Object {
      _setSoundNote(
        "The microphone couldn’t be used. Check the browser’s permission for "
        "this site.",
      );
    }
  }

  void _setSoundNote(String words) {
    soundNote = words;
    _soundNoteSet = true;
    notifyListeners();
  }

  /// What the sound panel says about what the preview is doing with the
  /// sound.
  String get soundStatus {
    if (_soundNoteSet) return soundNote;
    final microphone = audio.source == SoundSource.microphone;
    if (audio.source == SoundSource.live) {
      return "The preview follows the track that is playing. With nothing "
          "playing, it is silent.";
    }
    if (microphone) {
      return "The preview is listening to your microphone. It isn’t played "
          "back, recorded or sent anywhere.";
    }
    if (audio.audible) return "You’re hearing what the preview reacts to.";
    return audio.canHear
        ? "The preview reacts to this sound silently. Turn sound on to hear it."
        : "The preview reacts to this sound silently.";
  }

  void clearSoundNote() {
    _soundNoteSet = false;
    notifyListeners();
  }

  // Keeping the work.

  /// Keeps [session]'s document, and says so unless [quiet].
  Future<bool> save(StudioSession session, {bool quiet = false}) async {
    if (!quiet && !backend.canSave(session.document)) return false;
    final kept = await backend.save(session.document);
    notKept = !backend.keepsWork;
    if (!quiet) {
      if (kept) {
        toast(
          ToastKind.success,
          "Saved",
          features.tabs ? "Saved." : "Saved in this browser.",
        );
      } else {
        toast(
          ToastKind.error,
          "Not saved",
          backend.saveProblem ??
              (features.tabs
                  ? "That couldn’t be saved."
                  : "This browser wouldn’t keep it."),
        );
      }
    }
    notifyListeners();
    return kept;
  }

  /// Opens [session]'s document in the app, and says if that didn't work.
  Future<void> openInApp(StudioSession session) async {
    switch (await backend.openInApp(session.document)) {
      case StudioAppOpen.opened:
        break;
      case StudioAppOpen.openedWithoutDocument:
        toast(
          ToastKind.info,
          "Opened Amped",
          "This preset is too large to send. Download it and open the file "
              "in Amped.",
        );
      case StudioAppOpen.unavailable:
        toast(
          ToastKind.info,
          "Amped didn’t open",
          "It may not be installed, or this browser may have blocked the "
              "link. You can download Amped from the home page.",
        );
    }
  }

  Future<void> download(StudioSession session) async {
    await backend.download(session.document);
    session.document.markSaved();
    await save(session, quiet: true);
  }

  void resolveElsewhere({required bool keepMine}) {
    keptElsewhere = false;
    backend.resolveElsewhere(keepMine: keepMine);
    notifyListeners();
  }

  /// Closes [session]'s tab, once the user says what happens to what isn't
  /// saved.
  Future<void> close(StudioSession session) async {
    if (session.document.unsaved) {
      select(sessions.indexOf(session));
      final answer = await ask(
        StudioQuestion(
          title: "Save your changes?",
          body: "${session.document.stem} has changes that aren’t saved.",
          choices: const [
            StudioChoice("save", "Save"),
            StudioChoice("discard", "Don’t save"),
            StudioChoice("cancel", "Cancel", focused: true),
          ],
        ),
      );
      if (answer == "cancel") return;
      if (answer == "save" && !await save(session, quiet: true)) return;
    }
    _remove(session);
  }

  /// Closes [session]'s tab with no question, as when what it edits is gone.
  void discard(StudioSession session) => _remove(session);

  /// The tab of the document that [test] says is the one, if any.
  StudioSession? sessionWhere(bool Function(StudioDocument) test) =>
      sessions.where((s) => test(s.document)).firstOrNull;

  void _remove(StudioSession session) {
    final index = sessions.indexOf(session);
    if (index < 0) return;
    sessions.removeAt(index);
    backend.closed(session.document);
    final next = sessions.isEmpty
        ? -1
        : (index >= sessions.length
              ? sessions.length - 1
              : (index < _active ? _active - 1 : _active));
    _active = -2;
    _select(next);
    // Its picture is on screen until the next frame.
    Future.delayed(const Duration(milliseconds: 50), () {
      session.dispose();
      session.document.dispose();
    });
    if (sessions.isEmpty) onEmpty?.call();
  }

  /// Whether any document has work that isn't saved.
  bool get hasUnsaved => sessions.any((s) => s.document.unsaved);

  /// Leaving the studio: asks about each document with unsaved work, and
  /// returns whether to go on.
  Future<bool> confirmLeaving() async {
    for (final session in List.of(sessions)) {
      if (!session.document.unsaved) continue;
      select(sessions.indexOf(session));
      final answer = await ask(
        StudioQuestion(
          title: "Save your changes?",
          body: "${session.document.stem} has changes that aren’t saved.",
          choices: const [
            StudioChoice("save", "Save"),
            StudioChoice("discard", "Don’t save"),
            StudioChoice("cancel", "Cancel", focused: true),
          ],
        ),
      );
      if (answer == "cancel") return false;
      if (answer == "save" && !await save(session, quiet: true)) return false;
    }
    return true;
  }

  // Questions and toasts.

  Future<String> ask(StudioQuestion asked) {
    final pending = _answer;
    if (pending != null && !pending.isCompleted) pending.complete("cancel");
    final answer = _answer = Completer<String>();
    question = asked;
    notifyListeners();
    return answer.future;
  }

  void answer(String value) {
    final pending = _answer;
    _answer = null;
    question = null;
    notifyListeners();
    if (pending != null && !pending.isCompleted) pending.complete(value);
  }

  void toast(ToastKind kind, String title, String message) {
    toasts.add(StudioToast(kind, title, message));
    notifyListeners();
  }

  void dismiss(StudioToast toast) {
    if (toasts.remove(toast)) notifyListeners();
  }

  // The layout.

  /// Whether the studio is changing between its layouts.
  bool _morphing = false;

  /// Whether the drawer, empty, is still sliding shut after the studio left
  /// its expanded layout.
  bool drawerLeaving = false;

  /// The expanded layout. Going in, the panels travel to the side with the
  /// rest and the drawer then slides shut; going out, the drawer slides open
  /// first.
  Future<void> toggleExpanded() async {
    if (_morphing) return;
    _morphing = true;
    try {
      if (!expanded) {
        morphGeneration++;
        expanded = true;
        drawerOpen = true;
        backend.expandedChanged(expanded: true);
        notifyListeners();
        await Future<void>.delayed(const Duration(milliseconds: 800));
        drawerOpen = false;
        notifyListeners();
      } else {
        if (!drawerOpen) {
          drawerOpen = true;
          notifyListeners();
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        morphGeneration++;
        expanded = false;
        // The panels travel back to the page while the drawer, now empty,
        // stays open; it then slides shut.
        drawerLeaving = true;
        notifyListeners();
        await Future<void>.delayed(const Duration(milliseconds: 540));
        drawerOpen = false;
        notifyListeners();
        await Future<void>.delayed(const Duration(milliseconds: 320));
        // The window is given back to the page only now, with the studio
        // already where the page puts it.
        backend.expandedChanged(expanded: false);
        drawerLeaving = false;
        notifyListeners();
      }
    } finally {
      _morphing = false;
    }
  }

  void setDrawer({required bool open}) {
    drawerOpen = open;
    notifyListeners();
  }

  void setReference({required bool open}) {
    referenceOpen = open;
    notifyListeners();
  }

  Future<void> toggleMaximized() async {
    if (maximized) {
      maximized = false;
      notifyListeners();
      await backend.setFullscreen(fullscreen: false);
      return;
    }
    maximized = true;
    notifyListeners();
    await backend.setFullscreen(fullscreen: true);
  }

  /// A JSON copy of [value], as the preview's settings are.
  static Object? json(Object? value) => jsonDecode(jsonEncode(value));

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    for (final session in sessions) {
      session.dispose();
    }
    audio.dispose();
    backend.dispose();
    super.dispose();
  }
}
