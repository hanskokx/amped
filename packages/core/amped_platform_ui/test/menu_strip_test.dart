import "dart:ui" show CheckedState;

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    group(look.name, () {
      final picked = <String>[];
      setUp(picked.clear);

      MenuStripItem item(String id, String label, {bool? checked}) =>
          MenuStripItem(
            id: id,
            label: label,
            checked: checked,
            onSelected: () => picked.add(id),
          );

      Widget strip(
        List<MenuStripMenu> menus, {
        MenuStripController? controller,
      }) => PlatformMenuStrip(
        menus: menus,
        moreLabel: "More",
        controller: controller,
      );

      final menus = [
        MenuStripMenu(
          id: "file",
          label: "File",
          entries: [
            MenuStripSubmenu(
              id: "new",
              label: "New",
              entries: [item("newClassic", "Classic skin")],
            ),
            const MenuStripDivider(),
            item("save", "Save"),
          ],
        ),
        MenuStripMenu(
          id: "view",
          label: "View",
          entries: [item("grid", "Grid")],
        ),
      ];

      testWidgets("picks an item", (tester) async {
        await pump(tester, look, strip(menus));
        await press(tester, find.text("File"));
        await press(tester, find.text("Save"));
        expect(picked, ["save"]);
        expect(find.text("Save"), findsNothing);
      });

      testWidgets("a dimmed item does nothing", (tester) async {
        await pump(
          tester,
          look,
          strip(const [
            MenuStripMenu(
              id: "file",
              label: "File",
              entries: [MenuStripItem(id: "save", label: "Save")],
            ),
          ]),
        );
        await press(tester, find.text("File"));
        await press(tester, find.text("Save"));
        expect(picked, isEmpty);
        expect(find.text("Save"), findsOneWidget);
      });

      testWidgets("shows ticks and keys", (tester) async {
        await pump(
          tester,
          look,
          strip([
            MenuStripMenu(
              id: "file",
              label: "File",
              entries: [
                item("grid", "Grid", checked: true),
                MenuStripItem(
                  id: "save",
                  label: "Save",
                  onSelected: () {},
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.keyS,
                    control: true,
                  ),
                ),
              ],
            ),
          ]),
        );
        await press(tester, find.text("File"));
        expect(
          tester.getSemantics(find.text("Grid")).flagsCollection.isChecked,
          CheckedState.isTrue,
        );
        expect(find.textContaining("Ctrl"), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

      testWidgets("opens a submenu", (tester) async {
        await pump(tester, look, strip(menus));
        await press(tester, find.text("File"));
        await press(tester, find.text("New"));
        await press(tester, find.text("Classic skin"));
        expect(picked, ["newClassic"]);
      });

      testWidgets("moves by keyboard", (tester) async {
        final controller = MenuStripController();
        await pump(tester, look, strip(menus, controller: controller));
        Future<void> key(LogicalKeyboardKey key) async {
          await tester.sendKeyEvent(key);
          await settle(tester);
        }

        controller.enter();
        await settle(tester);
        expect(controller.isOpen, isTrue);
        await key(LogicalKeyboardKey.arrowRight);
        await key(LogicalKeyboardKey.arrowDown);
        await key(LogicalKeyboardKey.enter);
        expect(picked, ["grid"]);
        controller.enter();
        await settle(tester);
        await key(LogicalKeyboardKey.escape);
        expect(controller.isOpen, isFalse);
      });

      testWidgets("gives the focus back before it runs", (tester) async {
        final focus = FocusNode();
        final text = TextEditingController(text: "abcdef");
        addTearDown(focus.dispose);
        addTearDown(text.dispose);
        FocusNode? during;
        await pump(
          tester,
          look,
          Column(
            children: [
              strip([
                MenuStripMenu(
                  id: "edit",
                  label: "Edit",
                  entries: [
                    MenuStripItem(
                      id: "copy",
                      label: "Copy",
                      onSelected: () =>
                          during = FocusManager.instance.primaryFocus,
                    ),
                  ],
                ),
              ]),
              TextField(controller: text, focusNode: focus),
            ],
          ),
        );
        focus.requestFocus();
        await settle(tester);
        text.selection = const TextSelection(baseOffset: 1, extentOffset: 3);
        await press(tester, find.text("Edit"));
        await press(tester, find.text("Copy"));
        expect(during, focus);
        expect(
          text.selection,
          const TextSelection(baseOffset: 1, extentOffset: 3),
        );
      }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

      testWidgets("folds what does not fit", (tester) async {
        await pump(
          tester,
          look,
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: strip([
                for (var i = 0; i < 8; i++)
                  MenuStripMenu(
                    id: "m$i",
                    label: "Menu $i",
                    entries: [item("i$i", "Item $i")],
                  ),
              ]),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text("Menu 7"), findsNothing);
        await press(tester, find.text("More"));
        await press(tester, find.text("Menu 7"));
        await press(tester, find.text("Item 7"));
        expect(picked, ["i7"]);
      });
    });
  }
}
