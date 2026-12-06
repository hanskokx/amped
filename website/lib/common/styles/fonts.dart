import 'package:jaspr/dom.dart';

abstract class Fonts {
  /// The site's own text: whatever the system uses for its interface.
  static const FontFamily text = FontFamily.list([FontFamilies.systemUi, FontFamilies.sansSerif]);

  /// Code and numbers that line up.
  static const FontFamily code = FontFamily.list([
    FontFamilies.uiMonospace,
    FontFamily('SFMono-Regular'),
    FontFamily('Menlo'),
    FontFamily('Consolas'),
    FontFamily('Liberation Mono'),
    FontFamilies.monospace,
  ]);
}
