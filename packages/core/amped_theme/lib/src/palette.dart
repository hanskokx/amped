import "package:material_ui/material_ui.dart";

import "colors.dart";

/// The style's colors, carried by the theme: the widgets read them with
/// [AmpedPalette.of], so one widget is right in light, dark and every tint.
/// The dark violet [site] palette is the website's own (see [AmpedColors]).
class AmpedPalette extends ThemeExtension<AmpedPalette> {
  const AmpedPalette({
    required this.brightness,
    required this.syntax,
    required this.background,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.accentSoftest,
    required this.hot,
    required this.card,
    required this.line,
    required this.panel,
    required this.bad,
    required this.good,
    required this.code,
    required this.controlLine,
    required this.overlayLine,
    required this.track,
    required this.fieldLine,
    required this.control,
    required this.controlHover,
    required this.controlOn,
    required this.menuOpen,
    required this.dialog,
    required this.backdrop,
    required this.banner,
    required this.dropZone,
    required this.errorPanel,
    required this.errorLine,
    required this.errorMark,
    required this.lineNumber,
    required this.onBad,
    required this.selection,
    required this.drawerLine,
    required this.cardOverPageSolid,
    this.bold = const {},
    this.italic = const {},
  });

  /// The colors of the website: dark, with its violet accent.
  static const AmpedPalette site = AmpedPalette(
    brightness: Brightness.dark,
    syntax: AmpedColors.syntax,
    background: AmpedColors.background,
    text: AmpedColors.text,
    muted: AmpedColors.muted,
    accent: AmpedColors.accent,
    accentSoft: AmpedColors.accentSoft,
    accentSoftest: AmpedColors.accentSoftest,
    hot: AmpedColors.hot,
    card: AmpedColors.card,
    line: AmpedColors.line,
    panel: AmpedColors.panel,
    bad: AmpedColors.bad,
    good: AmpedColors.good,
    code: AmpedColors.code,
    controlLine: AmpedColors.controlLine,
    overlayLine: AmpedColors.overlayLine,
    track: AmpedColors.track,
    fieldLine: AmpedColors.fieldLine,
    control: AmpedColors.control,
    controlHover: AmpedColors.controlHover,
    controlOn: AmpedColors.controlOn,
    menuOpen: AmpedColors.menuOpen,
    dialog: AmpedColors.dialog,
    backdrop: AmpedColors.backdrop,
    banner: AmpedColors.banner,
    dropZone: AmpedColors.dropZone,
    errorPanel: AmpedColors.errorPanel,
    errorLine: AmpedColors.errorLine,
    errorMark: AmpedColors.errorMark,
    lineNumber: AmpedColors.lineNumber,
    onBad: AmpedColors.onBad,
    selection: AmpedColors.selection,
    drawerLine: AmpedColors.drawerLine,
    cardOverPageSolid: AmpedColors.cardOverPageSolid,
  );

  /// [site] on a light page.
  static const AmpedPalette light = AmpedPalette(
    brightness: Brightness.light,
    syntax: {
      "comment": Color.fromRGBO(110, 102, 134, 1),
      "keyword": Color.fromRGBO(122, 46, 214, 1),
      "header": Color.fromRGBO(148, 82, 0, 1),
      "property": Color.fromRGBO(0, 104, 156, 1),
      "value": Color.fromRGBO(52, 44, 72, 1),
      "string": Color.fromRGBO(52, 118, 32, 1),
      "number": Color.fromRGBO(150, 84, 0, 1),
      "color": Color.fromRGBO(150, 84, 0, 1),
      "function": Color.fromRGBO(24, 90, 180, 1),
      "builtin": Color.fromRGBO(176, 36, 108, 1),
      "control": Color.fromRGBO(0, 118, 96, 1),
      "operator": Color.fromRGBO(92, 82, 122, 1),
      "docComment": Color.fromRGBO(90, 96, 150, 1),
      "constant": Color.fromRGBO(168, 60, 10, 1),
      "variable": Color.fromRGBO(52, 44, 72, 1),
      "parameter": Color.fromRGBO(140, 62, 40, 1),
      "type": Color.fromRGBO(0, 112, 122, 1),
      "tag": Color.fromRGBO(122, 46, 214, 1),
      "attribute": Color.fromRGBO(0, 104, 156, 1),
      "punctuation": Color.fromRGBO(104, 96, 128, 1),
    },
    background: Color.fromRGBO(246, 244, 251, 1),
    text: Color.fromRGBO(28, 22, 43, 1),
    muted: Color.fromRGBO(93, 85, 116, 1),
    accent: Color.fromRGBO(122, 58, 240, 1),
    accentSoft: Color.fromRGBO(101, 41, 209, 1),
    accentSoftest: Color.fromRGBO(101, 41, 209, 0.55),
    hot: Color.fromRGBO(163, 94, 0, 1),
    card: Color.fromRGBO(255, 255, 255, 0.75),
    line: Color.fromRGBO(0, 0, 0, 0.11),
    panel: Color.fromRGBO(237, 234, 246, 1),
    bad: Color.fromRGBO(190, 30, 66, 1),
    good: Color.fromRGBO(32, 122, 56, 1),
    code: Color.fromRGBO(255, 255, 255, 1),
    controlLine: Color.fromRGBO(122, 58, 240, 0.3),
    overlayLine: Color.fromRGBO(122, 58, 240, 0.4),
    track: Color.fromRGBO(0, 0, 0, 0.18),
    fieldLine: Color.fromRGBO(0, 0, 0, 0.2),
    control: Color.fromRGBO(233, 228, 246, 1),
    controlHover: Color.fromRGBO(222, 214, 242, 1),
    controlOn: Color.fromRGBO(122, 58, 240, 0.18),
    menuOpen: Color.fromRGBO(214, 201, 245, 1),
    dialog: Color.fromRGBO(252, 251, 255, 1),
    backdrop: Color.fromRGBO(30, 22, 48, 0.45),
    banner: Color.fromRGBO(163, 94, 0, 0.12),
    dropZone: Color.fromRGBO(246, 244, 251, 0.6),
    errorPanel: Color.fromRGBO(255, 236, 241, 0.94),
    errorLine: Color.fromRGBO(190, 30, 66, 0.2),
    errorMark: Color.fromRGBO(190, 30, 66, 0.55),
    lineNumber: Color.fromRGBO(134, 126, 156, 1),
    onBad: Color.fromRGBO(255, 255, 255, 1),
    selection: Color.fromRGBO(122, 58, 240, 0.25),
    drawerLine: Color.fromRGBO(214, 210, 224, 1),
    cardOverPageSolid: Color.fromRGBO(250, 249, 253, 1),
  );

  /// The palette of [brightness] in the hue of [tint]. The colors that mean
  /// something (errors, warnings, success and code) keep their own. A skin's
  /// [text] color, if it has a hue, is what text is written in, made to read on
  /// the page.
  factory AmpedPalette.tinted(
    Brightness brightness,
    Color tint, {
    Color? text,
  }) {
    final base = brightness == Brightness.dark ? site : light;
    final written = text != null && HSLColor.fromColor(text).saturation >= 0.15
        ? text.withAlpha(255)
        : null;
    if (written == null && tint.toARGB32() == AmpedColors.accent.toARGB32()) {
      return base;
    }
    final from = HSLColor.fromColor(AmpedColors.accent);
    final to = HSLColor.fromColor(tint);
    final turn = to.hue - from.hue;
    // A gray tint has no hue to turn to.
    final chroma = to.saturation < 0.15 ? 0.08 : 1.0;
    Color turned(Color color) {
      final hsl = HSLColor.fromColor(color);
      if (hsl.saturation == 0) return color;
      return hsl
          .withHue((hsl.hue + turn) % 360)
          .withSaturation(hsl.saturation * chroma)
          .toColor();
    }

    final background = turned(base.background);
    // Some hues are far lighter or darker than violet at the same lightness.
    Color read(Color color, double contrast) =>
        legible(turned(color), background, contrast);
    return base.copyWith(
      background: background,
      text: written == null
          ? turned(base.text)
          : legible(written, background, 4.5),
      muted: written == null
          ? read(base.muted, 4.5)
          : legible(Color.lerp(written, background, 0.3)!, background, 4.5),
      accent: read(base.accent, 3),
      accentSoft: read(base.accentSoft, 4.5),
      accentSoftest: turned(base.accentSoftest),
      panel: turned(base.panel),
      code: turned(base.code),
      controlLine: turned(base.controlLine),
      overlayLine: turned(base.overlayLine),
      control: turned(base.control),
      controlHover: turned(base.controlHover),
      controlOn: turned(base.controlOn),
      menuOpen: turned(base.menuOpen),
      dialog: turned(base.dialog),
      backdrop: turned(base.backdrop),
      dropZone: turned(base.dropZone),
      lineNumber: turned(base.lineNumber),
      selection: turned(base.selection),
      drawerLine: turned(base.drawerLine),
      cardOverPageSolid: turned(base.cardOverPageSolid),
    );
  }

  /// The same style on [surface] (a dark color), with [accent] in the
  /// place of the site's violet and [text] on it: what the windows a skin
  /// colors wear.
  factory AmpedPalette.derive({
    required Color surface,
    required Color accent,
    required Color text,
    required Color muted,
  }) {
    Color toward(Color from, Color to, double amount) =>
        Color.lerp(from, to, amount)!;
    const white = Color(0xFFFFFFFF);
    final soft = toward(accent, white, 0.35);
    return site.copyWith(
      background: surface,
      text: text,
      muted: muted,
      accent: accent,
      accentSoft: soft,
      card: const Color(0x0BFFFFFF),
      line: const Color(0x17FFFFFF),
      control: toward(surface, accent, 0.12),
      controlHover: toward(surface, accent, 0.2),
      controlOn: accent.withValues(alpha: 0.28),
      controlLine: soft.withValues(alpha: 0.35),
      overlayLine: soft.withValues(alpha: 0.45),
      fieldLine: const Color(0x2EFFFFFF),
      dialog: toward(surface, accent, 0.07),
      panel: toward(surface, accent, 0.04),
    );
  }

  /// The theme's palette, or [site] under a theme that carries none.
  static AmpedPalette of(BuildContext context) =>
      Theme.of(context).extension<AmpedPalette>() ?? site;

  /// [color], made lighter or darker until it has [contrast] on
  /// [background].
  static Color legible(Color color, Color background, double contrast) {
    final step = background.computeLuminance() < 0.5 ? 0.02 : -0.02;
    var hsl = HSLColor.fromColor(color);
    while (contrastOf(hsl.toColor(), background) < contrast) {
      final next = (hsl.lightness + step).clamp(0.0, 1.0);
      if (next == hsl.lightness) break;
      hsl = hsl.withLightness(next);
    }
    return hsl.toColor();
  }

  /// The contrast ratio of two opaque colors, from 1 to 21.
  static double contrastOf(Color a, Color b) {
    final first = a.computeLuminance() + 0.05;
    final second = b.computeLuminance() + 0.05;
    return first > second ? first / second : second / first;
  }

  final Brightness brightness;

  /// The colors of the code in an editor, by what each stretch of it is.
  final Map<String, Color> syntax;

  /// The page.
  final Color background;
  final Color text;
  final Color muted;
  final Color accent;

  /// The accent as text and outlines read on the page.
  final Color accentSoft;
  final Color accentSoftest;

  /// What needs a look.
  final Color hot;

  /// A panel's fill.
  final Color card;

  /// A panel's outline.
  final Color line;

  /// A drawer's fill.
  final Color panel;

  /// What went wrong.
  final Color bad;

  /// What went right.
  final Color good;

  /// Behind code and in fields.
  final Color code;

  /// The outline of a button.
  final Color controlLine;

  /// The outline of a drawer, a menu or a dialog.
  final Color overlayLine;

  /// The part of a slider's track not reached.
  final Color track;

  /// The outline of a field to type in.
  final Color fieldLine;

  /// A button at rest.
  final Color control;

  /// A button under the pointer.
  final Color controlHover;

  /// A button switched on.
  final Color controlOn;

  /// A button and its menu, while the menu is open.
  final Color menuOpen;
  final Color dialog;
  final Color backdrop;
  final Color banner;
  final Color dropZone;
  final Color errorPanel;
  final Color errorLine;
  final Color errorMark;
  final Color lineNumber;

  /// Text on [bad].
  final Color onBad;
  final Color selection;

  /// [line] over [panel], but solid.
  final Color drawerLine;

  /// [card] over [code], but solid: an editor's bars.
  final Color cardOverPageSolid;

  /// The kinds of code written in bold, and in italics.
  final Set<String> bold;
  final Set<String> italic;

  /// How code of [kind] is written, or null when it is plain.
  TextStyle? syntaxStyle(String kind) {
    final color = syntax[kind];
    if (color == null) return null;
    return TextStyle(
      color: color,
      fontWeight: bold.contains(kind) ? FontWeight.bold : null,
      fontStyle: italic.contains(kind) ? FontStyle.italic : null,
    );
  }

  @override
  AmpedPalette copyWith({
    Brightness? brightness,
    Map<String, Color>? syntax,
    Color? background,
    Color? text,
    Color? muted,
    Color? accent,
    Color? accentSoft,
    Color? accentSoftest,
    Color? hot,
    Color? card,
    Color? line,
    Color? panel,
    Color? bad,
    Color? good,
    Color? code,
    Color? controlLine,
    Color? overlayLine,
    Color? track,
    Color? fieldLine,
    Color? control,
    Color? controlHover,
    Color? controlOn,
    Color? menuOpen,
    Color? dialog,
    Color? backdrop,
    Color? banner,
    Color? dropZone,
    Color? errorPanel,
    Color? errorLine,
    Color? errorMark,
    Color? lineNumber,
    Color? onBad,
    Color? selection,
    Color? drawerLine,
    Color? cardOverPageSolid,
    Set<String>? bold,
    Set<String>? italic,
  }) => AmpedPalette(
    brightness: brightness ?? this.brightness,
    syntax: syntax ?? this.syntax,
    background: background ?? this.background,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    accent: accent ?? this.accent,
    accentSoft: accentSoft ?? this.accentSoft,
    accentSoftest: accentSoftest ?? this.accentSoftest,
    hot: hot ?? this.hot,
    card: card ?? this.card,
    line: line ?? this.line,
    panel: panel ?? this.panel,
    bad: bad ?? this.bad,
    good: good ?? this.good,
    code: code ?? this.code,
    controlLine: controlLine ?? this.controlLine,
    overlayLine: overlayLine ?? this.overlayLine,
    track: track ?? this.track,
    fieldLine: fieldLine ?? this.fieldLine,
    control: control ?? this.control,
    controlHover: controlHover ?? this.controlHover,
    controlOn: controlOn ?? this.controlOn,
    menuOpen: menuOpen ?? this.menuOpen,
    dialog: dialog ?? this.dialog,
    backdrop: backdrop ?? this.backdrop,
    banner: banner ?? this.banner,
    dropZone: dropZone ?? this.dropZone,
    errorPanel: errorPanel ?? this.errorPanel,
    errorLine: errorLine ?? this.errorLine,
    errorMark: errorMark ?? this.errorMark,
    lineNumber: lineNumber ?? this.lineNumber,
    onBad: onBad ?? this.onBad,
    selection: selection ?? this.selection,
    drawerLine: drawerLine ?? this.drawerLine,
    cardOverPageSolid: cardOverPageSolid ?? this.cardOverPageSolid,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
  );

  @override
  AmpedPalette lerp(AmpedPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    final nearer = t < 0.5 ? this : other;
    return AmpedPalette(
      brightness: nearer.brightness,
      syntax: nearer.syntax,
      background: mix(background, other.background),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      accentSoftest: mix(accentSoftest, other.accentSoftest),
      hot: mix(hot, other.hot),
      card: mix(card, other.card),
      line: mix(line, other.line),
      panel: mix(panel, other.panel),
      bad: mix(bad, other.bad),
      good: mix(good, other.good),
      code: mix(code, other.code),
      controlLine: mix(controlLine, other.controlLine),
      overlayLine: mix(overlayLine, other.overlayLine),
      track: mix(track, other.track),
      fieldLine: mix(fieldLine, other.fieldLine),
      control: mix(control, other.control),
      controlHover: mix(controlHover, other.controlHover),
      controlOn: mix(controlOn, other.controlOn),
      menuOpen: mix(menuOpen, other.menuOpen),
      dialog: mix(dialog, other.dialog),
      backdrop: mix(backdrop, other.backdrop),
      banner: mix(banner, other.banner),
      dropZone: mix(dropZone, other.dropZone),
      errorPanel: mix(errorPanel, other.errorPanel),
      errorLine: mix(errorLine, other.errorLine),
      errorMark: mix(errorMark, other.errorMark),
      lineNumber: mix(lineNumber, other.lineNumber),
      onBad: mix(onBad, other.onBad),
      selection: mix(selection, other.selection),
      drawerLine: mix(drawerLine, other.drawerLine),
      cardOverPageSolid: mix(cardOverPageSolid, other.cardOverPageSolid),
      bold: nearer.bold,
      italic: nearer.italic,
    );
  }
}

/// `context.amped`: the palette of the theme around [this].
extension AmpedPaletteContext on BuildContext {
  AmpedPalette get amped => AmpedPalette.of(this);
}
