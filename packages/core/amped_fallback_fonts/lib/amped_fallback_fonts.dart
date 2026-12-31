/// Fonts for the text nothing else draws.
///
/// The files are fetched at build time; see `lib/fonts.json`.
library;

/// The fonts that stand in for glyphs the platform lacks.
abstract final class FallbackFonts {
  /// The families to try, in order, for a character the platform's own fonts
  /// lack: pass as `TextStyle.fontFamilyFallback`.
  static const List<String> families = [
    "packages/amped_fallback_fonts/NotoSansArabic",
    "packages/amped_fallback_fonts/NotoSansArmenian",
    "packages/amped_fallback_fonts/NotoSansBengali",
    "packages/amped_fallback_fonts/NotoSansDevanagari",
    "packages/amped_fallback_fonts/NotoSansEthiopic",
    "packages/amped_fallback_fonts/NotoSansGeorgian",
    "packages/amped_fallback_fonts/NotoSansGothic",
    "packages/amped_fallback_fonts/NotoSansGujarati",
    "packages/amped_fallback_fonts/NotoSansGurmukhi",
    "packages/amped_fallback_fonts/NotoSansHebrew",
    "packages/amped_fallback_fonts/NotoSansKannada",
    "packages/amped_fallback_fonts/NotoSansKhmer",
    "packages/amped_fallback_fonts/NotoSansLao",
    "packages/amped_fallback_fonts/NotoSansMalayalam",
    "packages/amped_fallback_fonts/NotoSansMyanmar",
    "packages/amped_fallback_fonts/NotoSansOgham",
    "packages/amped_fallback_fonts/NotoSansRunic",
    "packages/amped_fallback_fonts/NotoSansSinhala",
    "packages/amped_fallback_fonts/NotoSansSymbols",
    "packages/amped_fallback_fonts/NotoSansSymbols2",
    "packages/amped_fallback_fonts/NotoSansTamil",
    "packages/amped_fallback_fonts/NotoSansTelugu",
    "packages/amped_fallback_fonts/NotoSansThai",
    "packages/amped_fallback_fonts/NotoEmoji",
  ];
}
