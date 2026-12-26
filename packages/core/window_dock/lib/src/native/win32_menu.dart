import "dart:ffi";
import "dart:ui";

import "package:ffi/ffi.dart";

final DynamicLibrary _user32 = DynamicLibrary.open("user32.dll");

final _createPopupMenu = _user32
    .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
      "CreatePopupMenu",
    );
final _appendMenu = _user32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Uint32, IntPtr, Pointer<Utf16>),
      int Function(Pointer<Void>, int, int, Pointer<Utf16>)
    >("AppendMenuW");
final _destroyMenu = _user32
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      "DestroyMenu",
    );
final _trackPopupMenu = _user32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Uint32,
        Int32,
        Int32,
        Int32,
        Pointer<Void>,
        Pointer<Void>,
      ),
      int Function(
        Pointer<Void>,
        int,
        int,
        int,
        int,
        Pointer<Void>,
        Pointer<Void>,
      )
    >("TrackPopupMenu");
final _getForegroundWindow = _user32
    .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
      "GetForegroundWindow",
    );
final _getDpiForSystem = _user32
    .lookupFunction<Uint32 Function(), int Function()>(
      "GetDpiForSystem",
    );

final DynamicLibrary _kernel32 = DynamicLibrary.open("kernel32.dll");
final _getCurrentProcessId = _kernel32
    .lookupFunction<Uint32 Function(), int Function()>("GetCurrentProcessId");
final _getCurrentThreadId = _kernel32
    .lookupFunction<Uint32 Function(), int Function()>("GetCurrentThreadId");
final _getProcAddress = _kernel32
    .lookupFunction<
      IntPtr Function(Pointer<Void>, Pointer<Void>),
      int Function(Pointer<Void>, Pointer<Void>)
    >("GetProcAddress");
final _loadLibrary = _kernel32
    .lookupFunction<
      Pointer<Void> Function(Pointer<Utf16>),
      Pointer<Void> Function(Pointer<Utf16>)
    >("LoadLibraryW");

typedef _WinEventProc =
    Void Function(
      Pointer<Void>,
      Uint32,
      Pointer<Void>,
      Int32,
      Int32,
      Uint32,
      Uint32,
    );
final _setWinEventHook = _user32
    .lookupFunction<
      Pointer<Void> Function(
        Uint32,
        Uint32,
        Pointer<Void>,
        Pointer<NativeFunction<_WinEventProc>>,
        Uint32,
        Uint32,
        Uint32,
      ),
      Pointer<Void> Function(
        int,
        int,
        Pointer<Void>,
        Pointer<NativeFunction<_WinEventProc>>,
        int,
        int,
        int,
      )
    >("SetWinEventHook");
final _unhookWinEvent = _user32
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      "UnhookWinEvent",
    );
final _setWindowAttribute = DynamicLibrary.open("dwmapi.dll")
    .lookupFunction<
      Int32 Function(Pointer<Void>, Uint32, Pointer<Int32>, Uint32),
      int Function(Pointer<Void>, int, Pointer<Int32>, int)
    >("DwmSetWindowAttribute");

/// Windows has no documented way to draw its menus dark: these are uxtheme's
/// unnamed exports 135 (SetPreferredAppMode) and 136 (FlushMenuThemes), there
/// since Windows 10 1903.
void setMenuBrightness(Brightness? brightness) {
  using((arena) {
    final uxtheme = _loadLibrary("uxtheme.dll".toNativeUtf16(allocator: arena));
    final mode = _getProcAddress(uxtheme, Pointer.fromAddress(135));
    final flush = _getProcAddress(uxtheme, Pointer.fromAddress(136));
    if (mode == 0 || flush == 0) return;
    // Follow the system, or force dark or light.
    Pointer<NativeFunction<Int32 Function(Int32)>>.fromAddress(
      mode,
    ).asFunction<int Function(int)>()(
      switch (brightness) {
        null => 1,
        Brightness.dark => 2,
        Brightness.light => 3,
      },
    );
    Pointer<NativeFunction<Void Function()>>.fromAddress(
      flush,
    ).asFunction<void Function()>()();
  });
}

const int _eventMenuPopupStart = 0x0006;
const int _dwmwaWindowCornerPreference = 33;
const int _dwmwcpRound = 2;

/// Rounds a menu's window as it opens, as Windows 11's own menus are. Windows
/// 10 has no rounded corners and ignores it.
void _round(
  Pointer<Void> hook,
  int event,
  Pointer<Void> window,
  int object,
  int child,
  int thread,
  int time,
) => using((arena) {
  final preference = arena<Int32>()..value = _dwmwcpRound;
  _setWindowAttribute(
    window,
    _dwmwaWindowCornerPreference,
    preference,
    sizeOf<Int32>(),
  );
});

const int _mfString = 0x0000;
const int _mfGrayed = 0x0001;
const int _mfChecked = 0x0008;
const int _mfPopup = 0x0010;
const int _mfSeparator = 0x0800;
const int _tpmReturnCmd = 0x0100;

Pointer<Void> _build(List<Map<String, Object?>> items, Arena arena) {
  final menu = _createPopupMenu();
  for (final item in items) {
    if (item["separator"] == true) {
      _appendMenu(menu, _mfSeparator, 0, nullptr);
      continue;
    }
    var label = item["label"]! as String;
    final shortcut = item["shortcut"] as String?;
    if (shortcut != null) label = "$label\t$shortcut";
    var flags = _mfString;
    if (item["enabled"] == false) flags |= _mfGrayed;
    if (item["checked"] == true || item["mixed"] == true) flags |= _mfChecked;
    final children = item["items"] as List<Map<String, Object?>>?;
    if (children != null) {
      final submenu = _build(children, arena);
      _appendMenu(
        menu,
        flags | _mfPopup,
        submenu.address,
        label.toNativeUtf16(allocator: arena),
      );
    } else {
      _appendMenu(
        menu,
        flags,
        item["id"]! as int,
        label.toNativeUtf16(allocator: arena),
      );
    }
  }
  return menu;
}

/// Runs [show], which shows a menu and returns when it closes, rounding the
/// corners of the windows the menu opens meanwhile.
T withRoundedMenus<T>(T Function() show) {
  // Called back on this thread while the menu runs its message loop.
  final rounding = NativeCallable<_WinEventProc>.isolateLocal(_round);
  final hook = _setWinEventHook(
    _eventMenuPopupStart,
    _eventMenuPopupStart,
    nullptr,
    rounding.nativeFunction,
    _getCurrentProcessId(),
    _getCurrentThreadId(),
    0,
  );
  try {
    return show();
  } finally {
    _unhookWinEvent(hook);
    rounding.close();
  }
}

/// Shows the menu described by [items] at the global logical [position];
/// returns the chosen id or 0.
int popupMenu(List<Map<String, Object?>> items, Offset position) {
  return using((arena) {
    final menu = _build(items, arena);
    final scale = _getDpiForSystem() / 96.0;
    final chosen = withRoundedMenus(
      () => _trackPopupMenu(
        menu,
        _tpmReturnCmd,
        (position.dx * scale).round(),
        (position.dy * scale).round(),
        0,
        _getForegroundWindow(),
        nullptr,
      ),
    );
    _destroyMenu(menu);
    return chosen;
  });
}
