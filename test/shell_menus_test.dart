import "package:amped/src/app/shell_classic_host.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" show ClassicMenu;
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);
  setUp(() async => h = await ShellHarness.start());
  tearDown(() => h.stop());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  int count(List<NativeMenuItem> items) => items.fold(
    0,
    (sum, item) => sum + 1 + count(item.children),
  );

  test("every menu the classic skin pops up is built and shown", () async {
    final host = ShellClassicHost(h.shell);
    for (final menu in ClassicMenu.values) {
      host.showMenu(menu, null);
      await settle();
    }
    expect(h.host.menus, hasLength(ClassicMenu.values.length));
    for (final items in h.host.menus) {
      expect(items, isNotEmpty);
    }
  });

  test("the main menu has the player's submenus", () async {
    h.shell.showMainMenu();
    await settle();
    expect(count(h.host.menus.single), greaterThan(30));
  });

  test("the host passes what the skin asks to the shell", () async {
    final host = ShellClassicHost(h.shell);
    expect(host.skin, isNotNull);
    expect(host.player, same(h.player));
    expect(host.baseSize(SkinWindow.main), isNot(Size.zero));
    expect(host.fullSize(SkinWindow.main), isNot(Size.zero));
    host.setOpen(SkinWindow.eq, true);
    host.toggle(SkinWindow.eq);
    expect(host.isWindowVisible(SkinWindow.main), isTrue);
    expect(host.windowOrigin(SkinWindow.main), isA<Offset>());
    expect(host.windowOrigin(SkinWindow.video), Offset.zero);
    expect(host.cursorPosition, isA<Offset>());
    expect(
      host.toGlobal(SkinWindow.main, Offset.zero),
      host.windowOrigin(SkinWindow.main),
    );
    host.resize(SkinWindow.pl, const Size(300, 200));
    host.minimize();
    host.showAbout();
    host.showFileInfo();
    host.clickClassicVis();
    host.playlistNavigator = null;
    expect(host.playlistNavigator, isNull);
    expect(host.songTitleOverride.value, isNull);
    var heard = 0;
    void listener() => heard++;
    host.addListener(listener);
    h.shell.toggleAlbumArtLockAspect();
    host.removeListener(listener);
    expect(heard, greaterThan(0));
  });

  test("the dock and tray menus are built", () async {
    h.shell.tray.refresh();
    h.shell.showMenu([], const Offset(1, 1));
    await settle();
    expect(h.host.menus.last, isEmpty);
  });
}
