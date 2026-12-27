import "dart:async";
import "dart:convert";
import "dart:js_interop";
import "dart:math";

import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:web/web.dart" as web;

import "draft.dart";
import "web_audio.dart";

/// A preset that comes with Amped.
class _Bundled {
  const _Bundled(this.file, this.name, this.source);

  final String file;
  final String name;
  final String source;
}

/// What the website's studio needs of the page it is in: the browser keeps a
/// draft of the work, a file is downloaded rather than saved, and the studio
/// sits in a view that is as tall as it is, inside the page.
class WebBackend extends StudioBackend {
  WebBackend._(this._host, this._bundled, this._restored) : _stored = true {
    _listen();
  }

  static Future<WebBackend> create(web.HTMLElement host) async {
    final bundled = <_Bundled>[];
    for (final file in bundledPresets) {
      final source = (await rootBundle.loadString(
        "packages/amped_preset/assets/visualizers/$file.ampvis",
      )).replaceAll("\r\n", "\n");
      bundled.add(_Bundled(file, Preset.parse(source).name, source));
    }
    final backend = WebBackend._(host, bundled, readDraft());
    // Read before the studio starts, so that it starts on the link's preset.
    try {
      backend._initialLink = await _takeLink();
    } on FormatException catch (error) {
      backend._links.addError(error);
    }
    return backend;
  }

  final web.HTMLElement _host;
  final List<_Bundled> _bundled;
  final Draft? _restored;
  StudioController? _controller;

  @override
  StudioFeatures get features =>
      const StudioFeatures(openInApp: true, share: true);

  // The document.

  @override
  StudioDocument? initialDocument() {
    final restored = _restored;
    final document =
        restored?.document() ??
        () {
          final first = _bundled.first;
          return StudioDocument(
            source: first.source,
            label: first.name,
            bundled: first.file,
          );
        }();
    _cached = Draft.of(document).encode();
    return document;
  }

  @override
  String? get startNotice => (_restored?.unsaved ?? false)
      ? "Your work from last time is back."
      : null;

  @override
  List<StudioPresetGroup> get presets => [
    StudioPresetGroup([
      for (final preset
          in ([..._bundled]..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          )))
        StudioPresetItem(id: preset.file, name: preset.name),
    ]),
  ];

  @override
  StudioCheck check(StudioPresetItem item, StudioDocument? document) {
    if (document == null || document.bundled != item.id) {
      return StudioCheck.none;
    }
    final bundled = _bundled.where((p) => p.file == item.id).firstOrNull;
    if (bundled == null) return StudioCheck.none;
    return bundled.source == document.text
        ? StudioCheck.checked
        : StudioCheck.changed;
  }

  @override
  StudioDocument? open(StudioPresetItem item) {
    final preset = _bundled.where((p) => p.file == item.id).firstOrNull;
    if (preset == null) return null;
    return StudioDocument(
      source: preset.source,
      label: preset.name,
      bundled: preset.file,
    );
  }

  @override
  Future<StudioFile?> pickPreset() => _pick(".ampvis,text/plain");

  @override
  Future<StudioFile?> pickSound() => _pick("audio/*");

  Future<StudioFile?> _pick(String accept) {
    final done = Completer<StudioFile?>();
    final input = web.HTMLInputElement()
      ..type = "file"
      ..accept = accept;
    input
      ..addEventListener(
        "change",
        ((web.Event _) {
          final file = input.files?.item(0);
          done.complete(file == null ? null : _file(file));
        }).toJS,
      )
      ..addEventListener(
        "cancel",
        ((web.Event _) {
          if (!done.isCompleted) done.complete(null);
        }).toJS,
      )
      ..click();
    return done.future;
  }

  static final RegExp _audioName = RegExp(
    r"\.(mp3|flac|ogg|oga|opus|wav|m4a|aac|webm)$",
    caseSensitive: false,
  );

  StudioFile _file(web.File file) => StudioFile(
    name: file.name,
    size: file.size,
    isAudio: file.type.startsWith("audio/") || _audioName.hasMatch(file.name),
    read: () async => (await file.arrayBuffer().toDart).toDart.asUint8List(),
  );

  // Keeping the work.

  /// What the browser holds, as it was written, to tell whether there is
  /// anything new to save.
  late String _cached;
  bool _stored;
  bool _elsewhere = false;

  bool _dirty(StudioDocument document) =>
      Draft.of(document).encode() != _cached;

  @override
  bool canSave(StudioDocument document) => _dirty(document);

  @override
  bool get keepsWork => _stored;

  @override
  Future<bool> save(StudioDocument document) async {
    if (_elsewhere) return _stored;
    final stored = writeDraft(Draft.of(document));
    if (stored) _cached = Draft.of(document).encode();
    _stored = stored;
    return stored;
  }

  // Links.

  /// Holds what arrives until the studio listens.
  final _links = StreamController<SharedPreset>();

  SharedPreset? _initialLink;

  @override
  SharedPreset? get initialLink => _initialLink;

  @override
  Stream<SharedPreset> get links => _links.stream;

  /// The preset the page's address carries, if any. It is taken out of the
  /// address, so that a reload doesn't open it again.
  static Future<SharedPreset?> _takeLink() async {
    final hash = web.window.location.hash;
    if (hash.isEmpty) return null;
    final reading = ShareLink.read(hash.substring(1), _gunzip);
    try {
      return await reading;
    } finally {
      _setFragment("");
    }
  }

  Future<void> _followLink() async {
    try {
      final shared = await _takeLink();
      if (shared != null) _links.add(shared);
    } on FormatException catch (error) {
      _links.addError(error);
    }
  }

  static void _setFragment(String fragment) {
    final location = web.window.location;
    web.window.history.replaceState(
      web.window.history.state,
      "",
      "${location.pathname}${location.search}$fragment",
    );
  }

  static Stream<List<int>> _gunzip(List<int> bytes) async* {
    final blob = web.Blob([Uint8List.fromList(bytes).toJS].toJS);
    final reader =
        blob
                .stream()
                .pipeThrough(
                  web.DecompressionStream("gzip") as web.ReadableWritablePair,
                )
                .getReader()
            as web.ReadableStreamDefaultReader;
    var done = false;
    try {
      while (true) {
        final next = await reader.read().toDart;
        if (next.done) break;
        yield (next.value! as JSUint8Array).toDart;
      }
      done = true;
    } finally {
      if (!done) unawaited(reader.cancel().toDart);
    }
  }

  @override
  Future<StudioShare> share(StudioDocument document) async {
    final String fragment;
    try {
      fragment = await ShareLink.fragment(
        SharedPreset(
          source: document.text,
          file: document.file,
          values: document.values,
        ),
        _gzip,
      );
    } on Object {
      return StudioShare.failed;
    }
    final location = web.window.location;
    final link =
        "${location.origin}${location.pathname}${location.search}#$fragment";
    try {
      await web.window.navigator.clipboard.writeText(link).toDart;
      return StudioShare.copied;
    } on Object {
      _setFragment("#$fragment");
      return StudioShare.inAddressBar;
    }
  }

  /// Phones and tablets have no studio in Amped to open, and some say so
  /// loudly of a link they don't know.
  static bool get _handheld {
    final navigator = web.window.navigator;
    return RegExp("Android|iPhone|iPad|iPod").hasMatch(navigator.userAgent) ||
        // An iPad that says it is a Mac.
        (navigator.userAgent.contains("Macintosh") &&
            navigator.maxTouchPoints > 1);
  }

  /// The longest the preset's text may be, as it goes in the link.
  static const int _linkLimit = 24000;

  /// [bytes], gzipped by the browser.
  static Future<Uint8List> _gzip(List<int> bytes) async {
    final blob = web.Blob([Uint8List.fromList(bytes).toJS].toJS);
    final compressed = blob.stream().pipeThrough(
      web.CompressionStream("gzip") as web.ReadableWritablePair,
    );
    final buffer = await web.Response(compressed).arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  @override
  Future<StudioAppOpen> openInApp(StudioDocument document) async {
    if (_handheld) return StudioAppOpen.unavailable;
    // Gzipped where the browser can, and as it is where it can't.
    var key = "z";
    String encoded;
    try {
      encoded = base64Url
          .encode(await _gzip(utf8.encode(document.text)))
          .replaceAll("=", "");
    } on Object {
      key = "source";
      encoded = base64Url
          .encode(utf8.encode(document.text))
          .replaceAll("=", "");
    }
    final fits = encoded.length <= _linkLimit;
    final link =
        "amped://studio?name=${Uri.encodeQueryComponent(document.stem)}"
        "${fits ? "&$key=$encoded" : ""}"
        "${fits && document.values.isNotEmpty ? _settings(document) : ""}";
    // A page that hands a link to an app is left, or loses the focus, while
    // one that nothing answers is not.
    var handled = false;
    void left(web.Event _) => handled = true;
    final hidden = (web.Event _) {
      if (web.document.hidden) handled = true;
    }.toJS;
    final blurred = left.toJS;
    web.window.addEventListener("blur", blurred);
    web.document.addEventListener("visibilitychange", hidden);
    (web.document.createElement("a") as web.HTMLAnchorElement)
      ..href = link
      ..click();
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    web.window.removeEventListener("blur", blurred);
    web.document.removeEventListener("visibilitychange", hidden);
    if (!handled) return StudioAppOpen.unavailable;
    return fits ? StudioAppOpen.opened : StudioAppOpen.openedWithoutDocument;
  }

  static String _settings(StudioDocument document) {
    final json = utf8.encode(jsonEncode(document.values));
    return "&c=${base64Url.encode(json).replaceAll("=", "")}";
  }

  @override
  Future<void> download(StudioDocument document) async {
    final blob = web.Blob(
      [document.text.toJS].toJS,
      web.BlobPropertyBag(type: "text/plain;charset=utf-8"),
    );
    final url = web.URL.createObjectURL(blob);
    (web.document.createElement("a") as web.HTMLAnchorElement)
      ..href = url
      ..download = "${document.stem}.${Preset.extension}"
      ..click();
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  }

  @override
  void resolveElsewhere({required bool keepMine}) {
    if (keepMine) {
      _elsewhere = false;
      final document = _controller?.active?.document;
      if (document != null) unawaited(save(document));
    } else {
      web.window.location.reload();
    }
  }

  @override
  bool get guardsLeaving => true;

  @override
  bool get wrapLines => storedWrap;

  @override
  set wrapLines(bool value) => storedWrap = value;

  // Sound and pictures.

  @override
  StudioAudio createAudio() => WebAudio();

  @override
  PreviewRenderer createRenderer() => PreviewRenderer.create();

  @override
  void openLink(Uri uri) {
    web.window.open(uri.toString(), "_blank", "noopener");
  }

  // The page around the view.

  final ValueNotifier<Rect?> _viewport = ValueNotifier(null);

  @override
  ValueListenable<Rect?> get viewport => _viewport;

  bool _expanded = false;

  Rect? _resting;

  @override
  Rect? get restingRect => _resting;

  @override
  void expandedChanged({required bool expanded}) {
    if (expanded && !_expanded) {
      final box = _host.getBoundingClientRect();
      _resting = Rect.fromLTWH(box.left, box.top, box.width, box.height);
    }
    _expanded = expanded;
    web.document.documentElement!.classList.toggle("studio-expanded", expanded);
    if (!expanded) _host.style.removeProperty("height");
    Timer(const Duration(milliseconds: 50), _measure);
  }

  /// The page's own breakpoint is on the window, which is 32 pixels wider
  /// than the view.
  @override
  double get narrowBelow => 900 - 32;

  @override
  void contentHeightChanged(double height) {
    // Filling the window only happens where it is wide.
    if (_expanded && web.window.innerWidth > 900) return;
    _host.style.height = "${height.ceil()}px";
    _measure();
  }

  /// What of the view is in the window.
  void _measure() {
    final box = _host.getBoundingClientRect();
    final window = web.window.innerHeight.toDouble();
    final top = max(0.0, -box.top);
    final bottom = min(box.height, window - box.top);
    final next = Rect.fromLTRB(0, top, box.width, max(top + 1, bottom));
    if (next != _viewport.value) _viewport.value = next;
  }

  final _fullscreen = StreamController<bool>.broadcast();

  @override
  Stream<bool> get fullscreenChanges => _fullscreen.stream;

  @override
  Future<bool> setFullscreen({required bool fullscreen}) async {
    try {
      if (fullscreen) {
        await _host.requestFullscreen().toDart;
      } else if (web.document.fullscreenElement != null) {
        await web.document.exitFullscreen().toDart;
      }
    } on Object {
      // The studio covers the window by itself where the browser won't.
    }
    return true;
  }

  @override
  bool get prefersReducedMotion =>
      web.window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Files dragged onto the page.

  final _drops = StreamController<StudioFile>.broadcast();
  final _dragging = StreamController<bool>.broadcast();
  final _kept = StreamController<void>.broadcast();

  @override
  Stream<StudioFile> get drops => _drops.stream;

  @override
  Stream<bool> get dragging => _dragging.stream;

  @override
  Stream<void> get keptElsewhere => _kept.stream;

  @override
  void attach(StudioController controller) => _controller = controller;

  static bool _hasFiles(web.DragEvent event) =>
      event.dataTransfer?.types.toDart.any(
        (type) => type.toDart == "Files",
      ) ??
      false;

  void _listen() {
    void on(web.EventTarget target, String type, void Function(web.Event) f) =>
        target.addEventListener(type, f.toJS);
    // A link followed or pasted while the studio is open.
    on(web.window, "hashchange", (_) => unawaited(_followLink()));
    on(web.window, "scroll", (_) => _measure());
    on(web.window, "resize", (_) => _measure());
    on(web.document, "fullscreenchange", (_) {
      _fullscreen.add(web.document.fullscreenElement != null);
      Timer(const Duration(milliseconds: 50), _measure);
    });

    // Dragging in and out of the page's parts sends an enter and a leave for
    // each, so what is entered is counted: the target stays until the file
    // has left them all.
    var entered = 0;
    void show({required bool on}) {
      if (!on) entered = 0;
      _dragging.add(on);
    }

    on(web.window, "dragenter", (event) {
      if (!_hasFiles(event as web.DragEvent)) return;
      entered++;
      show(on: true);
    });
    on(web.window, "dragover", (event) {
      final drag = event as web.DragEvent;
      if (!_hasFiles(drag)) return;
      drag.preventDefault();
    });
    on(web.window, "dragleave", (event) {
      if (!_hasFiles(event as web.DragEvent)) return;
      if (--entered <= 0) show(on: false);
    });
    on(web.window, "drop", (event) {
      final drag = event as web.DragEvent;
      if (!_hasFiles(drag)) return;
      drag.preventDefault();
      show(on: false);
      final file = drag.dataTransfer?.files.item(0);
      if (file != null) _drops.add(_file(file));
    });

    on(web.window, "beforeunload", (event) {
      final document = _controller?.active?.document;
      if (document == null) return;
      // Only when leaving would lose something.
      if (_dirty(document) || (document.unsaved && (!_stored || _elsewhere))) {
        event.preventDefault();
      }
    });
    on(web.window, "storage", (event) {
      final change = event as web.StorageEvent;
      final document = _controller?.active?.document;
      if (change.key != draftKey || document == null) return;
      if (change.newValue == Draft.of(document).encode()) return;
      _elsewhere = true;
      _kept.add(null);
    });
    scheduleMicrotask(_measure);
  }

  @override
  void dispose() {
    unawaited(_links.close());
    unawaited(_fullscreen.close());
    unawaited(_drops.close());
    unawaited(_dragging.close());
    unawaited(_kept.close());
  }
}
