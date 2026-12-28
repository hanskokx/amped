import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "../controller/skin_studio_controller.dart";

/// Asks for a file's path, with [initial] filled in; null when called off.
Future<String?> askFileName(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  required String cancel,
  String initial = "",
}) => showGeneralDialog<String>(
  context: context,
  barrierColor: const Color(0x00000000),
  transitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => StudioBrightness(
    child: _NameDialog(
      title: title,
      body: body,
      confirm: confirm,
      cancel: cancel,
      initial: initial,
    ),
  ),
);

/// Asks before something that cannot be undone; true to go on.
Future<bool> askToConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  required String cancel,
  bool danger = false,
}) async =>
    await showGeneralDialog<bool>(
      context: context,
      barrierColor: const Color(0x00000000),
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => StudioBrightness(
        child: StudioDialogBox(
          title: title,
          body: body,
          onCancel: () => Navigator.of(context).pop(false),
          actions: [
            StudioButton(
              label: confirm,
              danger: danger,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            StudioButton(
              label: cancel,
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    ) ??
    false;

/// Asks whether to save changes before something that would lose them.
Future<LeaveAnswer> askAboutChanges(
  BuildContext context, {
  required String title,
  required String body,
  required String save,
  required String discard,
  required String cancel,
}) async {
  LeaveAnswer? answer;
  await showGeneralDialog<void>(
    context: context,
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) {
      void choose(LeaveAnswer chosen) {
        answer = chosen;
        Navigator.of(context).pop();
      }

      return StudioBrightness(
        child: StudioDialogBox(
          title: title,
          body: body,
          onCancel: () => choose(LeaveAnswer.cancel),
          actions: [
            StudioButton(
              label: save,
              autofocus: true,
              onPressed: () => choose(LeaveAnswer.save),
            ),
            StudioButton(
              label: discard,
              danger: true,
              onPressed: () => choose(LeaveAnswer.discard),
            ),
            StudioButton(
              label: cancel,
              onPressed: () => choose(LeaveAnswer.cancel),
            ),
          ],
        ),
      );
    },
  );
  return answer ?? LeaveAnswer.cancel;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.body,
    required this.confirm,
    required this.cancel,
    required this.initial,
  });

  final String title;
  final String body;
  final String confirm;
  final String cancel;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial,
  )..selection = _stem(widget.initial);
  final FocusNode _focus = FocusNode();

  // The name without its folder and suffix, ready to be typed over.
  static TextSelection _stem(String path) {
    final slash = path.lastIndexOf("/") + 1;
    final dot = path.lastIndexOf(".");
    return TextSelection(
      baseOffset: slash,
      extentOffset: dot > slash ? dot : path.length,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).pop(_name.text);

  @override
  Widget build(BuildContext context) {
    return StudioDialogBox(
      title: widget.title,
      body: widget.body,
      content: AmpedTextField(
        controller: _name,
        focusNode: _focus,
        semanticLabel: widget.body,
        onSubmitted: (_) => _done(),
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
}
