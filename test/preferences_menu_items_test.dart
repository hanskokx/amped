import "dart:ui";

import "package:amped/src/app/amped_menus.dart";
import "package:amped/src/app/menu_host.dart";
import "package:amped/src/app/quit_sequence.dart";
import "package:amped/src/app/shell_menu_bar.dart";
import "package:amped/src/app/window_hosts.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

class _Skins implements SkinManager {
  @override
  List<SkinInfo> get sortedSkins => const [];
  @override
  SkinInfo get active => const SkinInfo(name: "Amped Classic");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoWasabiHost implements WasabiHost {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Notes where Preferences was asked to open.
class _Shell implements MenuBarShell, AppLibraryMenus {
  final List<Object?> opened = [];

  @override
  final AppLocalizations localizations = lookupAppLocalizations(
    const Locale("en"),
  );
  @override
  final SkinManager skins = _Skins();
  @override
  final Skin skin = ClassicSkin(
    const SkinInfo(name: "Amped Classic"),
    ClassicSkinData(name: "Amped Classic", images: const {}),
  );
  @override
  final MediaLibrary library = MediaLibrary();

  @override
  void openSkinBrowser() => opened.add("skin browser");
  @override
  void openOnlineSkinBrowser() => opened.add("online skin browser");
  @override
  void showPreferences([PreferencesPage? page]) => opened.add(page);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Only the app's own windows and dialogs, which is all that Exit asks of it.
class _AppOnly implements AppMenus {
  int quits = 0;

  @override
  final AppLocalizations localizations = lookupAppLocalizations(
    const Locale("en"),
  );

  @override
  late final QuitSequence quitSequence = _Quit(this);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Quit implements QuitSequence {
  _Quit(this.shell);

  final _AppOnly shell;

  @override
  Future<void> quit() async => shell.quits++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test("a menu is built from only the part of the app it uses", () {
    final shell = _AppOnly();

    AmpedMenus.exit(shell).onSelected!();

    expect(shell.quits, 1);
  });

  test("the Skins menu opens each skin browser", () {
    final opened = <String>[];
    final items = SkinsMenu.items(
      localizations: lookupAppLocalizations(const Locale("en")),
      skins: _Skins(),
      skin: ClassicSkin(
        const SkinInfo(name: "Amped Classic"),
        ClassicSkinData(name: "Amped Classic", images: const {}),
      ),
      wasabi: _NoWasabiHost(),
      onOpenBrowser: () => opened.add("skin browser"),
      onOpenOnlineBrowser: () => opened.add("online skin browser"),
    );
    void choose(String label) =>
        items.singleWhere((item) => item.label == label).onSelected!();

    choose("Skin Browser...");
    choose("Online Skin Browser...");

    expect(opened, ["skin browser", "online skin browser"]);
  });

  test("Media Library Preferences opens its own page", () {
    final shell = _Shell();

    AmpedMenus.mediaLibraryView(shell)
        .singleWhere((item) => item.label == "Media Library Preferences...")
        .onSelected!();

    expect(shell.opened, [mediaLibraryPreferences]);
  });

  test("the macOS menu bar tells the skin browsers apart", () async {
    final shell = _Shell();
    final menuBar = ShellMenuBar(shell);

    await menuBar.handleCall(const MethodCall("skinBrowser"));
    await menuBar.handleCall(const MethodCall("onlineSkinBrowser"));

    expect(shell.opened, ["skin browser", "online skin browser"]);
  });
}
