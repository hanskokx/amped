import "dart:typed_data";
import "dart:ui" as ui;

import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// An image of the skin, at its own size on a checkerboard, with its size in
/// pixels. This is a viewer; the graphics editor comes later.
class SkinImageView extends StatefulWidget {
  const SkinImageView({required this.bytes, super.key});

  final Uint8List bytes;

  @override
  State<SkinImageView> createState() => _SkinImageViewState();
}

class _SkinImageViewState extends State<SkinImageView> {
  ui.Image? _image;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(SkinImageView old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) _decode();
  }

  Future<void> _decode() async {
    try {
      final image = await decodeImageFromList(widget.bytes);
      if (!mounted) return;
      setState(() {
        _image = image;
        _failed = false;
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final image = _image;
    if (_failed || image == null) {
      return Center(child: Text(l10n.skinStudioCannotShow));
    }
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Image.memory(
                widget.bytes,
                width: image.width.toDouble(),
                height: image.height.toDouble(),
                filterQuality: FilterQuality.none,
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(l10n.skinStudioImageSize(image.width, image.height)),
        ),
      ],
    );
  }
}
