import "dart:convert";
import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "skin_text_box.dart";

// More than any readme, and no more than is worth laying out.
const int _maxBytes = 64 * 1024;

/// The license and readme files in the skin folder [directory], each with its
/// text, in name order.
List<(String, String)> readSkinNotes(Directory? directory) {
  if (directory == null) return const [];
  final notes = <(String, String)>[];
  try {
    for (final file
        in directory
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()) {
      if (!isSkinNotes(file.path) || file.lengthSync() > _maxBytes) continue;
      final bytes = file.readAsBytesSync();
      String text;
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        // Old skins' text files.
        text = latin1.decode(bytes);
      }
      notes.add((file.uri.pathSegments.last, text));
    }
  } on FileSystemException {
    // A skin that cannot be read has none to show.
  }
  return notes
    ..sort((a, b) => a.$1.toLowerCase().compareTo(b.$1.toLowerCase()));
}

/// The license and readme of a skin, each folded under its file's name.
class SkinNotes extends StatefulWidget {
  const SkinNotes({required this.directory, super.key});

  /// The skin's folder; null for a skin with no files of its own.
  final Directory? directory;

  @override
  State<SkinNotes> createState() => _SkinNotesState();
}

class _SkinNotesState extends State<SkinNotes> {
  late List<(String, String)> _notes = readSkinNotes(widget.directory);

  @override
  void didUpdateWidget(SkinNotes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.directory?.path != widget.directory?.path) {
      _notes = readSkinNotes(widget.directory);
    }
  }

  @override
  Widget build(BuildContext context) => _notes.isEmpty
      ? const SizedBox.shrink()
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (name, text) in _notes)
              SkinTextBox(
                key: ValueKey("${widget.directory!.path}/$name"),
                title: name,
                text: text,
                initiallyExpanded: false,
              ),
          ],
        );
}
