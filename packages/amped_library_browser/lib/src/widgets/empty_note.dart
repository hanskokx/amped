import "package:flutter/widgets.dart";

/// What a pane says when it has nothing to list: [text] in the panes' own
/// text, centered in all the room the pane is given, with the [actions] that
/// would fill it (buttons) under it.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {this.actions = const [], super.key});

  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(text, textAlign: TextAlign.center),
            ...actions,
          ],
        ),
      ),
    ),
  );
}
