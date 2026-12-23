import "package:amped_studio_ui/amped_studio_ui.dart" show StudioDocumentTab;
import "package:flutter/widgets.dart";

import "../model/session.dart";
import "../theme/colors.dart";
import "scope.dart";

/// The open documents as tabs, as a browser has them: the name of the preset
/// and a close button, which shows a white dot while the work isn't saved.
class StudioTabBar extends StatelessWidget {
  const StudioTabBar({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return Container(
      height: 36,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AmpedColors.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, session) in controller.sessions.indexed)
              _Tab(
                key: ObjectKey(session),
                session: session,
                selected: i == controller.activeIndex,
                onSelect: () => controller.select(i),
                onClose: () => controller.close(session),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.session,
    required this.selected,
    required this.onSelect,
    required this.onClose,
    super.key,
  });

  final StudioSession session;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final document = session.document;
    return ListenableBuilder(
      listenable: document,
      builder: (context, _) => StudioDocumentTab(
        title: document.title,
        selected: selected,
        unsaved: document.unsaved,
        onSelect: onSelect,
        onClose: onClose,
        closeLabel: "Close the tab",
      ),
    );
  }
}
