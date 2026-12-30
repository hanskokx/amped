import "dart:ui";

import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart" show BoxConstraints;
import "package:window_dock/window_dock.dart";

/// A native window that only remembers what it was asked.
class FakeNativeWindow implements NativeWindow {
  @override
  Rect frame = const Rect.fromLTWH(100, 100, 400, 300);
  @override
  bool isVisible = true;
  final List<String> calls = [];
  bool alwaysOnTop = false;
  Size? minSize;
  bool resizable = true;
  bool transparent = false;
  bool fullscreen = false;

  ({double width, double inset, double radius, double bottom})? sidebarGlass;

  @override
  void setSidebarGlass({
    required double width,
    required double inset,
    required double radius,
    double bottom = 0,
  }) => sidebarGlass = (
    width: width,
    inset: inset,
    radius: radius,
    bottom: bottom,
  );

  @override
  void configure({bool frameless = true, bool transparent = false}) {
    this.transparent = transparent;
    calls.add("configure");
  }

  @override
  void setFrame(Rect rect) {
    frame = rect;
    calls.add("frame");
  }

  @override
  void setPosition(Offset topLeft) {
    frame = topLeft & frame.size;
    calls.add("position");
  }

  @override
  void setAlwaysOnTop(bool alwaysOnTop) => this.alwaysOnTop = alwaysOnTop;

  @override
  void setMinSize(Size size) => minSize = size;

  @override
  void setResizable(bool resizable) => this.resizable = resizable;

  @override
  void setFullscreen(bool on) => fullscreen = on;

  @override
  void show() => isVisible = true;

  @override
  void hide() => isVisible = false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(RegExp(r'"(.*)"').firstMatch("${invocation.memberName}")![1]!);
    return null;
  }
}

/// A window controller with no window behind it.
class FakeWindow extends ChangeNotifier implements AppWindowController {
  FakeWindow({
    required this.size,
    this.constraints,
    this.title,
    this.delegate,
  });

  final Size size;
  final BoxConstraints? constraints;
  final String? title;
  final AppWindowDelegate? delegate;
  final FakeNativeWindow native = FakeNativeWindow();
  bool destroyed = false;
  int activations = 0;

  @override
  PlatformWindowHandle? get platformHandle => null;

  @override
  bool isActivated = false;
  @override
  bool isMinimized = false;

  @override
  void setMinimized(bool minimized) {
    isMinimized = minimized;
    notifyListeners();
  }

  /// The window system reports a change of the window.
  void report() => notifyListeners();

  @override
  void activate() => activations++;

  @override
  void destroy() {
    destroyed = true;
    delegate?.onWindowDestroyed();
  }

  /// The user closes the window from its title bar.
  void requestClose() => delegate!.onWindowCloseRequested(this);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The windows an app made, and the screens they sit on.
class FakeWindowHost {
  final List<FakeWindow> windows = [];
  List<Rect> workAreas = [const Rect.fromLTWH(0, 0, 1600, 1000)];
  Offset cursor = Offset.zero;

  FakeWindow create({
    required Size size,
    BoxConstraints? constraints,
    String? title,
    AppWindowDelegate? delegate,
  }) {
    final window = FakeWindow(
      size: size,
      constraints: constraints,
      title: title,
      delegate: delegate,
    );
    windows.add(window);
    return window;
  }

  NativeWindow nativeOf(AppWindowController window) =>
      (window as FakeWindow).native;

  List<Rect> areas() => workAreas;

  Offset pointer() => cursor;

  /// The menus shown, in order.
  final List<List<NativeMenuItem>> menus = [];

  bool showMenu(
    List<NativeMenuItem> items,
    Offset position, {
    double opacity = 1,
  }) {
    menus.add(items);
    return false;
  }
}
