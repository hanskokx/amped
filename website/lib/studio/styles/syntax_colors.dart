import 'package:amped_preset/amped_preset.dart';
import 'package:jaspr/dom.dart';

/// The colors of the code in the editor, by what each stretch of it is.
abstract class SyntaxColors {
  static const Map<PresetSpanKind, Color> byKind = {
    PresetSpanKind.comment: Color.rgb(135, 127, 160),
    PresetSpanKind.keyword: Color.rgb(199, 155, 255),
    PresetSpanKind.header: Color.rgb(255, 178, 62),
    PresetSpanKind.property: Color.rgb(127, 212, 255),
    PresetSpanKind.value: Color.rgb(222, 216, 238),
    PresetSpanKind.string: Color.rgb(168, 224, 143),
    PresetSpanKind.number: Color.rgb(255, 213, 154),
    PresetSpanKind.color: Color.rgb(255, 213, 154),
    PresetSpanKind.function: Color.rgb(111, 188, 255),
    PresetSpanKind.builtin: Color.rgb(255, 158, 196),
    PresetSpanKind.control: Color.rgb(143, 240, 208),
    PresetSpanKind.operator: Color.rgb(180, 171, 205),
  };
}
