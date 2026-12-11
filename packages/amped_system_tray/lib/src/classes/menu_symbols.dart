import "dart:typed_data";
import "dart:ui";

import "package:fluentui_system_icons/fluentui_system_icons.dart";
import "package:flutter/painting.dart";
import "package:flutter/widgets.dart" show IconData;

/// The pictures for the tray menu's symbols on Windows.
///
/// A menu item names an SF Symbol, which only macOS can draw. The Windows
/// menu takes a picture instead, so each symbol the menus use is drawn here
/// from the Fluent icon that stands for it, the set Windows' own menus use, once for a light menu and once
/// for a dark one. A symbol with no icon here has none in the menu.
abstract final class MenuSymbols {
  /// `nativeapi` scales a menu picture to this size, so it is drawn at it.
  static const int size = 32;

  static const double _glyph = 24;

  static const Map<String, IconData> _icons = {
    "eye": FluentIcons.eye_20_regular,
    "eye.slash": FluentIcons.eye_off_20_regular,
    "macwindow.on.rectangle": FluentIcons.window_multiple_20_regular,
    "paintpalette": FluentIcons.color_20_regular,
    "gearshape": FluentIcons.settings_20_regular,
    "pin": FluentIcons.pin_20_regular,
    "bell": FluentIcons.alert_20_regular,
    "bell.badge": FluentIcons.alert_on_20_regular,
    "rectangle.compress.vertical":
        FluentIcons.arrow_minimize_vertical_20_regular,
    "power": FluentIcons.power_20_regular,
    "globe": FluentIcons.globe_20_regular,
  };

  static const String _textPrefix = "text:";

  static const Color _onDark = Color(0xFFE8E8E8);
  static const Color _onLight = Color(0xFF202020);

  static final Map<Brightness, Map<String, Uint8List>> _pictures = {};

  /// Whether [symbol] is one this class can draw.
  static bool knows(String symbol) =>
      _icons.containsKey(symbol) || symbol.startsWith(_textPrefix);

  /// Draws every symbol, for both menu colors. Call it before the menu is
  /// built; [of] answers from what it drew.
  static Future<void> prepare() async {
    if (_pictures.isNotEmpty) return;
    for (final brightness in Brightness.values) {
      final color = brightness == Brightness.dark ? _onDark : _onLight;
      final drawn = <String, Uint8List>{};
      for (final entry in _icons.entries) {
        final bytes = await _draw(
          String.fromCharCode(entry.value.codePoint),
          TextStyle(
            fontFamily: entry.value.fontFamily,
            package: entry.value.fontPackage,
            fontSize: _glyph,
            color: color,
          ),
        );
        if (bytes != null) drawn[entry.key] = bytes;
      }
      _pictures[brightness] = drawn;
    }
  }

  /// The picture of [symbol] (PNG bytes) for the menu in the system's current
  /// colors, or null when there is none. A "text:" symbol is drawn on demand
  /// by [prepareText], not here.
  static Uint8List? of(String symbol) {
    final brightness = PlatformDispatcher.instance.platformBrightness;
    return _pictures[brightness]?[symbol];
  }

  /// Draws the characters of each "text:" symbol among [symbols]. A symbol
  /// with text is not a fixed set, so the host asks for the ones it has.
  static Future<void> prepareText(Iterable<String> symbols) async {
    for (final symbol in symbols) {
      if (!symbol.startsWith(_textPrefix)) continue;
      for (final brightness in Brightness.values) {
        final drawn = _pictures.putIfAbsent(brightness, () => {});
        if (drawn.containsKey(symbol)) continue;
        final bytes = await _draw(
          symbol.substring(_textPrefix.length),
          TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: brightness == Brightness.dark ? _onDark : _onLight,
          ),
        );
        if (bytes != null) drawn[symbol] = bytes;
      }
    }
  }

  static Future<Uint8List?> _draw(String text, TextStyle style) async {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    painter.paint(
      canvas,
      Offset((size - painter.width) / 2, (size - painter.height) / 2),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    final data = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    painter.dispose();
    return data?.buffer.asUint8List();
  }
}
