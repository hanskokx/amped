import "dart:convert";
import "dart:ffi";
import "dart:ui" show VoidCallback;

import "package:amped_logging/amped_logging.dart";
import "package:ffi/ffi.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:window_dock/window_dock.dart";

import "macos_bindings.dart" as native;
import "tray_host.dart";
import "tray_menu_spec.dart";

/// The macOS tray: a status item in the menu bar with its own native menu,
/// which shows each item's cover or SF Symbol as it is and updates labels in
/// place while it is open.
class MacTrayHost implements TrayHost {
  /// How tall the menu bar picture is, in points.
  static const double _iconHeight = 18;

  Pointer<Void>? _handle;
  NativeCallable<native.SelectedCallback>? _selected;
  Map<int, VoidCallback> _callbacks = {};

  @override
  bool get available => _handle != null;

  @override
  Future<bool> start({
    required String iconAsset,
    required String tooltip,
    required List<NativeMenuItem> items,
    VoidCallback? onActivate,
  }) async {
    if (_handle != null) return true;
    final handle = native.atCreate();
    if (handle == nullptr) {
      _log("The system could not create a status item", Level.warning);
      return false;
    }
    _handle = handle;
    _selected = NativeCallable<native.SelectedCallback>.listener(_onSelected);
    try {
      final data = await rootBundle.load(iconAsset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      using((arena) {
        final png = arena<Uint8>(bytes.length);
        png.asTypedList(bytes.length).setAll(0, bytes);
        // The picture is in color, so it is not drawn as a template.
        native.atSetIcon(handle, png, bytes.length, _iconHeight, 0);
      });
    } on Object catch (error) {
      _log("The tray icon image did not load: $error", Level.warning);
    }
    using((arena) {
      native.atSetTooltip(handle, tooltip.toNativeUtf8(allocator: arena));
    });
    setMenu(items);
    native.atSetVisible(handle, 1);
    _log("Tray icon set up", Level.info);
    return true;
  }

  void _onSelected(int id) => _callbacks[id]?.call();

  @override
  void setMenu(List<NativeMenuItem> items) {
    final handle = _handle;
    final selected = _selected;
    if (handle == null || selected == null) return;
    final callbacks = <int, VoidCallback>{};
    final json = jsonEncode(encodeTrayMenu(items, callbacks));
    _callbacks = callbacks;
    using((arena) {
      final ok = native.atSetMenu(
        handle,
        json.toNativeUtf8(allocator: arena),
        selected.nativeFunction,
      );
      if (ok == 0) _log("The tray menu could not be created", Level.warning);
    });
  }

  @override
  void update(List<NativeMenuItem> items, {bool partial = false}) {
    final handle = _handle;
    if (handle == null) return;
    // A partial update is only the head of the menu: the callbacks of the
    // rest must stay.
    final callbacks = <int, VoidCallback>{};
    final json = jsonEncode(
      encodeTrayMenu(items, callbacks, withPictures: false),
    );
    if (!partial) _callbacks = callbacks;
    using((arena) {
      native.atUpdateMenu(handle, json.toNativeUtf8(allocator: arena));
    });
  }

  @override
  void dispose() {
    final handle = _handle;
    if (handle != null) native.atDispose(handle);
    _handle = null;
    _selected?.close();
    _selected = null;
    _callbacks = {};
  }

  static void _log(String message, Level level) =>
      Arcane.log(message, level: level, module: "Tray");
}
