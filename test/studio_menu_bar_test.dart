import "package:amped/src/app/studio_menu_bar.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// The lines of the only menu of what was [sent].
List<Map<Object?, Object?>> _entries(Object? sent) =>
    (((sent! as List<Object?>).single! as Map<Object?, Object?>)["entries"]!
            as List<Object?>)
        .cast();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("test.studioMenus");
  late List<Object?> sent;
  var front = true;

  setUp(() {
    sent = [];
    front = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, "setDocumentMenus");
          sent.add(call.arguments);
          return null;
        });
  });

  StudioMenuBar bar() {
    final menuBar = StudioMenuBar(channel: channel, isFront: () => front);
    addTearDown(menuBar.dispose);
    return menuBar;
  }

  List<MenuStripMenu> menus({VoidCallback? save, String label = "Save"}) => [
    MenuStripMenu(
      id: "file",
      label: "File",
      entries: [
        MenuStripItem(id: "save", label: label, onSelected: save),
        const MenuStripDivider(),
        const MenuStripSubmenu(
          id: "more",
          label: "More",
          entries: [
            MenuStripItem(id: "grid", label: "Grid", checked: true),
          ],
        ),
      ],
    ),
  ];

  test("menus go to the system only while the studio is in front", () async {
    front = false;
    final menuBar = bar()..show(menus(save: () {}));
    await pumpEventQueue();
    expect(sent, isEmpty);

    front = true;
    menuBar.frontChanged();
    await pumpEventQueue();
    expect(sent, hasLength(1));

    front = false;
    menuBar.frontChanged();
    await pumpEventQueue();
    expect(sent.last, isNull);

    front = true;
    menuBar
      ..show(menus(save: () {}, label: "Keep"))
      ..frontChanged();
    await pumpEventQueue();
    expect(_entries(sent.last).first["label"], "Keep");
  });

  test("the same menus are sent once", () async {
    final menuBar = bar()..show(menus(save: () {}));
    menuBar
      ..show(menus(save: () {}))
      ..frontChanged();
    await pumpEventQueue();
    expect(sent, hasLength(1));
    menuBar.show(menus());
    await pumpEventQueue();
    expect(sent, hasLength(2));
  });

  test("a menu is described for the system", () async {
    bar().show(menus(save: () {}));
    await pumpEventQueue();
    expect(sent.single, [
      {
        "id": "file",
        "label": "File",
        "entries": [
          {
            "type": "item",
            "id": "save",
            "label": "Save",
            "enabled": true,
            "checked": null,
            "key": null,
            "modifiers": <String>[],
          },
          {"type": "divider"},
          {
            "type": "submenu",
            "id": "more",
            "label": "More",
            "entries": [
              {
                "type": "item",
                "id": "grid",
                "label": "Grid",
                "enabled": false,
                "checked": true,
                "key": null,
                "modifiers": <String>[],
              },
            ],
          },
        ],
      },
    ]);
  });

  test("keys are written as the system names them", () async {
    final keys = {
      LogicalKeyboardKey.f2: "\uF705",
      LogicalKeyboardKey.f12: "\uF70F",
      LogicalKeyboardKey.equal: "=",
      LogicalKeyboardKey.minus: "-",
      LogicalKeyboardKey.semicolon: ";",
      LogicalKeyboardKey.slash: "/",
      LogicalKeyboardKey.digit0: "0",
      LogicalKeyboardKey.keyS: "s",
    };
    bar().show([
      MenuStripMenu(
        id: "m",
        label: "M",
        entries: [
          for (final (i, key) in keys.keys.indexed)
            MenuStripItem(
              id: "$i",
              label: "$i",
              shortcut: SingleActivator(
                key,
                meta: true,
                shift: true,
                alt: true,
                control: true,
              ),
            ),
        ],
      ),
    ]);
    await pumpEventQueue();
    final entries = _entries(sent.single);
    expect([for (final e in entries) e["key"]], keys.values);
    expect(entries.first["modifiers"], [
      "command",
      "shift",
      "option",
      "control",
    ]);
  });

  test("a pick after another window came to the front does nothing", () async {
    var ran = 0;
    final menuBar = bar()..show(menus(save: () => ran++));
    front = false;
    menuBar
      ..frontChanged()
      ..picked("save");
    expect(ran, 0);
  });

  test("a pick runs what the menu does now, and nothing late", () async {
    final ran = <String>[];
    final menuBar = bar()
      ..show(menus(save: () => ran.add("old")))
      ..show(menus(save: () => ran.add("new")))
      ..picked("save");
    expect(ran, ["new"]);
    menuBar
      ..picked("unknown")
      ..picked("grid")
      ..show(null)
      ..picked("save");
    expect(ran, ["new"]);
  });
}
