import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// The words drawn in [color] on a picture of [width] by [height], with their
/// top left corner [at] the pixel. Each pixel is either colored or clear, so
/// that small letters stay crisp.
Future<Uint32List> textPixels(
  String words, {
  required int size,
  required int color,
  required int width,
  required int height,
  required (int, int) at,
}) async {
  final painter = TextPainter(
    text: TextSpan(
      text: words,
      style: TextStyle(color: Color(color), fontSize: size.toDouble()),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), Offset(at.$1.toDouble(), at.$2.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  ))!;
  picture.dispose();
  image.dispose();
  painter.dispose();
  return Uint32List.fromList([
    for (var i = 0; i < width * height * 4; i += 4)
      bytes.getUint8(i + 3) < 128 ? 0 : color | 0xFF000000,
  ]);
}

/// Asks for words and their size; null when called off or nothing was typed.
Future<(String, int)?> askText(
  BuildContext context, {
  required String title,
  required String body,
  required String sizeLabel,
  required String confirm,
  required String cancel,
}) => showGeneralDialog<(String, int)>(
  context: context,
  barrierColor: const Color(0x00000000),
  transitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => StudioBrightness(
    child: _TextDialog(
      title: title,
      body: body,
      sizeLabel: sizeLabel,
      confirm: confirm,
      cancel: cancel,
    ),
  ),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.body,
    required this.sizeLabel,
    required this.confirm,
    required this.cancel,
  });

  final String title;
  final String body;
  final String sizeLabel;
  final String confirm;
  final String cancel;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final TextEditingController _words = TextEditingController();
  final FocusNode _focus = FocusNode();
  int _size = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _words.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(
    context,
  ).pop(_words.text.trim().isEmpty ? null : (_words.text, _size));

  @override
  Widget build(BuildContext context) => StudioDialogBox(
    title: widget.title,
    body: widget.body,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AmpedTextField(
          controller: _words,
          focusNode: _focus,
          semanticLabel: widget.body,
          onSubmitted: (_) => _done(),
        ),
        PlatformMaterial(
          type: MaterialType.transparency,
          child: Semantics(
            label: widget.sizeLabel,
            child: PlatformSlider(
              value: _size.toDouble(),
              min: 6,
              max: 72,
              label: "$_size",
              divisions: 66,
              onChanged: (value) => setState(() => _size = value.round()),
            ),
          ),
        ),
        Text("${widget.sizeLabel}: $_size"),
      ],
    ),
    onCancel: () => Navigator.of(context).pop(),
    actions: [
      StudioButton(label: widget.confirm, onPressed: _done),
      StudioButton(
        label: widget.cancel,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}
