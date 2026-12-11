import "package:amped/src/app/desktop_navigator.dart";
import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart" show AppWindowController;

class _Dialogs implements DialogManager {
  final List<AmpedDialog> opened = [];
  final List<AmpedDialog> closed = [];

  @override
  final Map<AmpedDialog, AppWindowController> windows = {};

  @override
  void open(AmpedDialog dialog) => opened.add(dialog);

  @override
  void close(AmpedDialog dialog) => closed.add(dialog);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test("each destination is its own dialog window", () {
    final dialogs = _Dialogs();
    final navigator = DesktopNavigator(dialogs);

    navigator
      ..open(AppDestination.preferences)
      ..open(AppDestination.about)
      ..close(AppDestination.preferences);

    expect(dialogs.opened, [AmpedDialog.preferences, AmpedDialog.about]);
    expect(dialogs.closed, [AmpedDialog.preferences]);
  });

  test("the skins and the media sources are pages of the preferences", () {
    final dialogs = _Dialogs();
    final told = <AppDestination>[];
    final navigator = DesktopNavigator(dialogs, onOpen: told.add);

    navigator
      ..open(AppDestination.skins)
      ..open(AppDestination.mediaSources);

    // The window is told what to show before it opens.
    expect(told, [AppDestination.skins, AppDestination.mediaSources]);
    expect(dialogs.opened, [AmpedDialog.preferences, AmpedDialog.preferences]);
  });

  test("a destination is open while its window is", () {
    final dialogs = _Dialogs();
    final navigator = DesktopNavigator(dialogs);
    expect(navigator.isOpen(AppDestination.about), isFalse);

    dialogs.windows[AmpedDialog.about] = _Controller();

    expect(navigator.isOpen(AppDestination.about), isTrue);
    expect(navigator.isOpen(AppDestination.preferences), isFalse);
  });
}

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
