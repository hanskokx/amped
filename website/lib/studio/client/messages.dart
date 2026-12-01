/// What the studio's page and its preview worker send each other.
library;

import 'dart:js_interop';

/// A message either way. [t] says what it is: the page sends `load` and
/// `frame`, and the worker answers each with `loaded`, `picture` or `failed`.
extension type Message._(JSObject _) implements JSObject {
  external Message({
    String t,

    /// Which load it belongs to, so that late answers can be dropped.
    int run,

    // load
    String source,

    /// The values the user set, by control ID, as JSON.
    String config,

    // frame
    double time,
    JSFloat32Array? left,
    JSFloat32Array? right,
    int width,
    int height,
    String? title,
    int position,
    int length,
    double titleAge,
    Mask? mask,

    // picture
    JSArrayBuffer pixels,
    TitleStyle style,
    bool overBudget,
    double milliseconds,

    // failed
    String reason,
  });

  external String get t;
  external int get run;
  external String get source;
  external String get config;
  external double get time;
  external JSFloat32Array? get left;
  external JSFloat32Array? get right;
  external int get width;
  external int get height;
  external String? get title;
  external int get position;
  external int get length;
  external double get titleAge;
  external Mask? get mask;
  external JSArrayBuffer get pixels;
  external TitleStyle get style;
  external bool get overBudget;
  external double get milliseconds;
  external String get reason;
}

/// The shape of the title's letters, as `VisTitleMask` holds it.
extension type Mask._(JSObject _) implements JSObject {
  external Mask({String title, JSUint8Array alpha, int width, int height, double margin});

  external String get title;
  external JSUint8Array get alpha;
  external int get width;
  external int get height;
  external double get margin;
}

/// The look of the title, as `VisTitleStyle` holds it.
extension type TitleStyle._(JSObject _) implements JSObject {
  external TitleStyle({double x, double y, double align, double size, int color, double alpha});

  external double get x;
  external double get y;
  external double get align;
  external double get size;
  external int get color;
  external double get alpha;
}
