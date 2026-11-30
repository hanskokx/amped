import "package:material_ui/material_ui.dart";

import "mobile_library_view.dart";
import "mobile_shell.dart";

export "mobile_library_view.dart"
    show folderName, mobileSections, mobileSources;

/// The Media Library as a page of its own, filling the screen. The skin's
/// frame is its title bar, whose close button goes back.
class MobileLibraryPage extends StatelessWidget {
  const MobileLibraryPage({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: MobileLibraryView(
        shell: shell,
        onClose: () => Navigator.of(context).maybePop(),
      ),
    ),
  );
}
