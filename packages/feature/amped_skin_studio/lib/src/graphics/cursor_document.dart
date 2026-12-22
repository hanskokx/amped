import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";

import "bitmap_document.dart";
import "edited_file.dart";

/// One frame of a cursor being edited: the picture drawn on (the largest size
/// in the file), its hotspot, and the file's other sizes, kept as they are.
class CursorArt {
  CursorArt(this.source, this.picture, this.hotspotX, this.hotspotY);

  factory CursorArt.of(CursorFrame frame) {
    final image = frame.largest;
    return CursorArt(
      frame,
      BitmapDocument.fromRgba(image.width, image.height, image.rgba),
      image.hotspotX,
      image.hotspotY,
    );
  }

  final CursorFrame source;
  final BitmapDocument picture;
  int hotspotX;
  int hotspotY;

  CursorArt clone() => CursorArt(source, picture.clone(), hotspotX, hotspotY);

  CursorFrame toFrame() {
    final largest = source.largest;
    return CursorFrame([
      for (final image in source.images)
        if (identical(image, largest))
          CursorImage(
            width: picture.width,
            height: picture.height,
            rgba: picture.toRgba(),
            hotspotX: hotspotX,
            hotspotY: hotspotY,
          )
        // A hotspot that was moved moves in the other sizes to match.
        else if (hotspotX != largest.hotspotX || hotspotY != largest.hotspotY)
          image.withHotspot(
            (hotspotX * image.width ~/ picture.width).clamp(0, image.width - 1),
            (hotspotY * image.height ~/ picture.height).clamp(
              0,
              image.height - 1,
            ),
          )
        else
          image,
    ]);
  }
}

typedef _Step = ({CursorArt art, int jiffies});

/// A `.cur` or `.ani` being edited. An animated one is a list of steps, each
/// showing a frame for a time; steps may share a frame, and then share what
/// is drawn on it. A still one has one step.
///
/// What is drawn is undone by the picture's own undo; adding, removing,
/// moving and timing frames by [undo].
class CursorDocument implements EditedFile {
  CursorDocument._(
    this._steps, {
    required this.animated,
    this.title,
    this.author,
  });

  /// The cursor in [bytes], a `.cur` or `.ani` by [path]; null for anything
  /// else or a file that cannot be read.
  static CursorDocument? decode(String path, Uint8List bytes) {
    final lower = path.toLowerCase();
    if (lower.endsWith(".cur")) {
      return switch (readCur(bytes)) {
        CursorReadSucceeded(:final value) => CursorDocument._([
          (art: CursorArt.of(value), jiffies: defaultJiffies),
        ], animated: false),
        CursorReadFailed() => null,
      };
    }
    if (!lower.endsWith(".ani")) return null;
    switch (readAni(bytes)) {
      case CursorReadFailed():
        return null;
      case CursorReadSucceeded(:final value):
        final arts = [for (final f in value.frames) CursorArt.of(f)];
        return CursorDocument._(
          [
            for (final step in value.steps)
              (art: arts[step.frame], jiffies: step.jiffies),
          ],
          animated: true,
          title: value.title,
          author: value.author,
        );
    }
  }

  /// A new cursor file for [path]: 32 pixels each way and see-through.
  static Uint8List blankBytes(String path) {
    final frame = CursorFrame.single(CursorImage.blank(32, 32));
    return path.toLowerCase().endsWith(".ani")
        ? writeAni(AnimatedCursor.uniform([frame]))
        : writeCur(frame);
  }

  /// How long a new frame shows, in 1/60 s.
  static const int defaultJiffies = 6;

  final bool animated;
  final String? title;
  final String? author;

  List<_Step> _steps;
  final List<(List<_Step>, int)> _undo = [];
  int _selected = 0;

  int get length => _steps.length;

  /// The step shown and drawn on.
  int get selected => _selected;
  set selected(int step) => _selected = step.clamp(0, _steps.length - 1);

  CursorArt artAt(int step) => _steps[step].art;
  int jiffiesAt(int step) => _steps[step].jiffies;
  CursorArt get art => artAt(_selected);

  bool get canUndo => _undo.isNotEmpty;

  void setHotspot(int x, int y) {
    art
      ..hotspotX = x.clamp(0, art.picture.width - 1)
      ..hotspotY = y.clamp(0, art.picture.height - 1);
  }

  void undo() {
    if (_undo.isEmpty) return;
    final (steps, at) = _undo.removeLast();
    _steps = steps;
    selected = at;
  }

  void _remember() => _undo.add((List.of(_steps), _selected));

  bool get canAdd => animated && _steps.length < CursorLimits.maxFrames;

  /// Puts a copy of the shown frame after it, and shows the copy.
  void duplicate() {
    if (!canAdd) return;
    _remember();
    _steps.insert(_selected + 1, (
      art: art.clone(),
      jiffies: _steps[_selected].jiffies,
    ));
    _selected++;
  }

  void remove() {
    if (_steps.length < 2) return;
    _remember();
    _steps.removeAt(_selected);
    selected = _selected;
  }

  /// Moves the shown step one toward the start ([by] -1) or the end (1).
  void move(int by) {
    final to = _selected + by;
    if (to < 0 || to >= _steps.length) return;
    _remember();
    _steps.insert(to, _steps.removeAt(_selected));
    _selected = to;
  }

  void setJiffies(int jiffies) {
    if (jiffies < 1 || jiffies == _steps[_selected].jiffies) return;
    _remember();
    _steps[_selected] = (art: art, jiffies: jiffies);
  }

  /// Brings in `.png` pictures: after the shown frame of an animated cursor,
  /// or in place of a still one's. False, and nothing changed, when one of
  /// them cannot be a cursor picture.
  bool importPngs(List<Uint8List> pngs) {
    final arts = <CursorArt>[];
    for (final png in pngs) {
      switch (cursorImageFromPng(png)) {
        case CursorReadFailed():
          return false;
        case CursorReadSucceeded(:final value):
          arts.add(CursorArt.of(CursorFrame.single(value)));
      }
    }
    if (arts.isEmpty) return true;
    if (!animated) {
      _remember();
      _steps = [(art: arts.first, jiffies: defaultJiffies)];
      return true;
    }
    if (_steps.length + arts.length > CursorLimits.maxFrames) return false;
    _remember();
    _steps.insertAll(_selected + 1, [
      for (final art in arts) (art: art, jiffies: defaultJiffies),
    ]);
    _selected++;
    return true;
  }

  @override
  Uint8List encode() =>
      animated ? encodeAnimated() : writeCur(_steps.first.art.toFrame());

  /// The cursor as a `.ani`, whether it is animated or still.
  Uint8List encodeAnimated() {
    final arts = <CursorArt>[];
    final steps = <CursorStep>[];
    for (final step in _steps) {
      var index = arts.indexOf(step.art);
      if (index < 0) {
        index = arts.length;
        arts.add(step.art);
      }
      steps.add(CursorStep(index, step.jiffies));
    }
    return writeAni(
      AnimatedCursor(
        frames: [for (final art in arts) art.toFrame()],
        steps: steps,
        title: title,
        author: author,
      ),
    );
  }
}
