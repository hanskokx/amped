import "package:flutter/foundation.dart";
import "package:flutter/painting.dart";

import "text.dart";

/// How the studios' editor sets its code. A null is the editor's own.
@immutable
class EditorFont {
  const EditorFont({
    this.family,
    this.size,
    this.lineHeight,
    this.letterSpacing = 0,
    this.ligatures = false,
    this.features = "",
  });

  final String? family;
  final double? size;

  /// As a multiple of the size.
  final double? lineHeight;
  final double letterSpacing;
  final bool ligatures;

  /// OpenType features as typed: `ss01`, `-zero`, `cv02=3`.
  final String features;

  static final RegExp _feature = RegExp(r"^(-)?([A-Za-z0-9]{4})(?:=(\d+))?$");

  List<FontFeature> get fontFeatures => [
    for (final tag in ["liga", "calt"])
      ligatures ? FontFeature.enable(tag) : FontFeature.disable(tag),
    for (final word in features.split(RegExp(r"[\s,]+")))
      if (_feature.firstMatch(word) case final m?)
        FontFeature(
          m[2]!,
          m[1] != null ? 0 : int.parse(m[3] ?? "1"),
        ),
  ];

  /// The style of code, where the editor's own size and line are [size] and
  /// [line] pixels.
  TextStyle style({required double size, required double line, Color? color}) {
    final pixels = this.size ?? size;
    final own = AmpedText.code(size: pixels, color: color);
    return TextStyle(
      // Merged into the app's text, a family would be taken for one of its
      // package's, so this style takes nothing from around it.
      inherit: false,
      textBaseline: TextBaseline.alphabetic,
      // Amped's code font stands in for what a chosen one lacks.
      fontFamily: family ?? own.fontFamily,
      fontFamilyFallback: family == null ? null : [own.fontFamily!],
      fontSize: pixels,
      height: lineHeight ?? line / size,
      color: color,
      fontWeight: FontWeight.w400,
      decoration: TextDecoration.none,
      letterSpacing: letterSpacing,
      fontFeatures: fontFeatures,
    );
  }

  /// The style of a family's name, set in the family itself.
  static TextStyle named(String? family, TextStyle around) => family == null
      ? around
      : TextStyle(
          inherit: false,
          textBaseline: TextBaseline.alphabetic,
          fontFamily: family,
          fontFamilyFallback: around.fontFamily == null
              ? null
              : [around.fontFamily!],
          fontSize: around.fontSize,
          height: around.height,
          fontWeight: around.fontWeight,
          color: around.color,
        );

  EditorFont copyWith({
    String? Function()? family,
    double? Function()? size,
    double? Function()? lineHeight,
    double? letterSpacing,
    bool? ligatures,
    String? features,
  }) => EditorFont(
    family: family == null ? this.family : family(),
    size: size == null ? this.size : size(),
    lineHeight: lineHeight == null ? this.lineHeight : lineHeight(),
    letterSpacing: letterSpacing ?? this.letterSpacing,
    ligatures: ligatures ?? this.ligatures,
    features: features ?? this.features,
  );

  Map<String, Object?> toJson() => {
    "family": family,
    "size": size,
    "lineHeight": lineHeight,
    "letterSpacing": letterSpacing,
    "ligatures": ligatures,
    "features": features,
  };

  factory EditorFont.fromJson(Map<String, Object?> json) => EditorFont(
    family: json["family"] as String?,
    size: (json["size"] as num?)?.toDouble(),
    lineHeight: (json["lineHeight"] as num?)?.toDouble(),
    letterSpacing: (json["letterSpacing"] as num?)?.toDouble() ?? 0,
    ligatures: json["ligatures"] == true,
    features: json["features"] as String? ?? "",
  );

  @override
  bool operator ==(Object other) =>
      other is EditorFont && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);
}
