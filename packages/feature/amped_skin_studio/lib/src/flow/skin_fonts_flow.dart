import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";

/// Adds the font [files] to the skin of [controller], in [folder], and says in
/// the console what became of them.
void addSkinFonts(
  SkinStudioController controller,
  SkinStudioLocalizations l10n,
  List<(String, Uint8List)> files, {
  String folder = "",
}) {
  if (files.isEmpty) return;
  if (controller.project.kind != SkinKind.modern) {
    controller.log(l10n.skinStudioFontsModernOnly, ConsoleSeverity.error);
    return;
  }
  final (:added, :rejected) = controller.addFonts(files, folder: folder);
  for (final path in added) {
    controller.log(l10n.skinStudioFontAdded(path));
  }
  for (final name in rejected) {
    controller.log(l10n.skinStudioNotAFont(name), ConsoleSeverity.error);
  }
}
