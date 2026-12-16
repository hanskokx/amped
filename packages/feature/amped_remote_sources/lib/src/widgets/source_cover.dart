import "dart:typed_data";

import "package:amped_library/amped_library.dart";
import "package:material_ui/material_ui.dart";

/// The badge of a source: a podcast's own cover once it is known, else the
/// icon of its kind.
class SourceCover extends StatefulWidget {
  const SourceCover({required this.type, this.cover, super.key});

  final RemoteSourceType type;

  /// Gets the show's cover, when there is a way to; asked once.
  final Future<Uint8List?> Function()? cover;

  @override
  State<SourceCover> createState() => _SourceCoverState();
}

class _SourceCoverState extends State<SourceCover> {
  late final Future<Uint8List?>? _cover = widget.cover?.call();

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final cover = _cover;
    if (cover == null) return SourceTypeIcon(type);
    return FutureBuilder<Uint8List?>(
      future: cover,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return SourceTypeIcon(type);
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            bytes,
            width: SourceTypeIcon.size,
            height: SourceTypeIcon.size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => SourceTypeIcon(type),
          ),
        );
      },
    );
  }
}
