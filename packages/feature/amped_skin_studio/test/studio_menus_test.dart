import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_studio/src/commands/command_state.dart";
import "package:amped_skin_studio/src/commands/studio_command_id.dart";
import "package:amped_skin_studio/src/commands/studio_menus.dart";
import "package:amped_skin_studio/src/generated/skin_studio_localizations_en.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

final l10n = SkinStudioLocalizationsEn();

CommandStates everything([VoidCallback? run]) => {
  for (final id in StudioCommandId.values) id: CommandState(run ?? () {}),
};

List<MenuStripMenu> menusFor(
  DocumentKind document, [
  CommandStates? states,
  List<RecentEntry> recent = const [],
]) => studioMenus(
  l10n,
  states ?? everything(),
  document: document,
  platform: TargetPlatform.linux,
  recent: recent,
);

Iterable<MenuStripEntry> flatten(List<MenuStripEntry> entries) sync* {
  for (final entry in entries) {
    yield entry;
    if (entry is MenuStripSubmenu) yield* flatten(entry.entries);
  }
}

Iterable<MenuStripItem> items(List<MenuStripMenu> menus) => [
  for (final menu in menus) ...flatten(menu.entries),
].whereType<MenuStripItem>();

MenuStripItem item(List<MenuStripMenu> menus, String id) =>
    items(menus).firstWhere((i) => i.id == id);

void main() {
  test("the menus are the eight of the design", () {
    expect(
      [for (final menu in menusFor(DocumentKind.picture)) menu.id],
      ["file", "edit", "document", "layer", "select", "view", "window", "help"],
    );
  });

  test("every command is in a menu, or is for the palette alone", () {
    final shown = {
      for (final kind in DocumentKind.values)
        ...items(menusFor(kind)).map((i) => i.id),
    };
    const paletteOnly = {
      StudioCommandId.parameterHints,
      StudioCommandId.preview,
      StudioCommandId.consoleTab,
      StudioCommandId.referenceTab,
    };
    expect(
      shown,
      StudioCommandId.values
          .toSet()
          .difference(paletteOnly)
          .map((e) => e.name)
          .toSet(),
    );
  });

  test("two commands share a key only where one of them is for code", () {
    final shared = <(StudioCommandId, StudioCommandId)>{};
    for (final a in StudioCommandId.values) {
      for (final b in StudioCommandId.values) {
        if (b.index <= a.index) continue;
        final same = a.keys.any(
          (x) => b.keys.any(
            (y) =>
                x.trigger == y.trigger &&
                x.control == y.control &&
                x.meta == y.meta &&
                x.shift == y.shift &&
                x.alt == y.alt,
          ),
        );
        if (same) shared.add((a, b));
      }
    }
    // Ctrl+G is one of group's keys, and M+Shift+G is toggleGraphics.
    expect(shared, {
      (StudioCommandId.transform, StudioCommandId.goToSymbol),
      (StudioCommandId.goToLine, StudioCommandId.group),
    });
  });

  test("a command nobody supplies is dimmed", () {
    final menus = menusFor(DocumentKind.picture, {});
    expect(item(menus, "save").onSelected, isNull);
  });

  test("Document follows the file", () {
    List<String> document(DocumentKind kind) => [
      for (final entry in menusFor(kind)[2].entries)
        switch (entry) {
          MenuStripItem(:final id) || MenuStripSubmenu(:final id) => id,
          MenuStripDivider() => "-",
        },
    ];
    expect(document(DocumentKind.picture), [
      "placeImage",
      "canvasSize",
      "hueSaturation",
      "replaceColor",
      "showInXml",
      "-",
      "goTo",
    ]);
    expect(document(DocumentKind.cursor), [
      "hueSaturation",
      "replaceColor",
      "importImages",
      "importStrip",
      "makeAnimated",
      "-",
      "goTo",
    ]);
    expect(document(DocumentKind.code), [
      "run",
      "compile",
      "format",
      "compareSaved",
      "-",
      "goTo",
    ]);
    expect(document(DocumentKind.none), ["goTo"]);
  });

  test("recent skins are listed by name", () {
    var opened = 0;
    final menus = menusFor(DocumentKind.none, {}, [
      (name: "One", open: () => opened++),
    ]);
    final recent = item(menus, "recent/0");
    expect(recent.label, "One");
    recent.onSelected!();
    expect(opened, 1);
  });

  test("a key is shown in the platform's own way", () {
    final linux = item(menusFor(DocumentKind.picture), "save").shortcut!;
    expect((linux.trigger, linux.control), (LogicalKeyboardKey.keyS, true));
    expect(
      StudioCommandId.save.shownKey(TargetPlatform.macOS)!.meta,
      isTrue,
    );
  });

  test("only the command that applies shows the key they share", () {
    final code = menusFor(DocumentKind.code, {
      StudioCommandId.goToSymbol: CommandState(() {}),
    });
    expect(item(code, "goToSymbol").shortcut, isNotNull);
    expect(item(code, "transform").shortcut, isNull);
  });

  test("the palette lists what can run, with a state's own label", () {
    final listed = paletteCommands({
      StudioCommandId.run: CommandState(() {}, label: "Stop"),
      StudioCommandId.save: CommandState(() {}),
      StudioCommandId.undo: const CommandState(null),
    });
    expect(
      [for (final (id, _) in listed) id],
      [
        StudioCommandId.save,
        StudioCommandId.run,
      ],
    );
    expect(listed.last.$2.label, "Stop");
  });
}
