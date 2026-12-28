import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

Future<(SkinStudioController, FakeHost)> _open(
  WidgetTester tester,
  String path,
) async {
  final c = SkinStudioController(sampleProject(), unsaved: true);
  addTearDown(c.dispose);
  final host = FakeHost();
  await pumpStudio(tester, c, host);
  c
    ..createFile("art.png", size: (16, 16))
    ..open(path);
  await tester.pumpAndSettle();
  return (c, host);
}

Future<void> _chord(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool meta = false,
  bool shift = false,
}) async {
  final mod = meta
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(mod);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(mod);
  await tester.pumpAndSettle();
}

bool _barOpen(WidgetTester tester) => tester
    .widget<PlatformMenuStrip>(find.byType(PlatformMenuStrip))
    .controller!
    .isOpen;

void main() {
  for (final meta in [false, true]) {
    final name = meta ? "Cmd" : "Ctrl";

    testWidgets("$name+S saves once", (tester) async {
      final (_, host) = await _open(tester, "art.png");
      await _chord(tester, LogicalKeyboardKey.keyS, meta: meta);
      expect(host.saves, 1);
    });

    testWidgets("$name+A, C and V work on the picture", (tester) async {
      final (c, _) = await _open(tester, "art.png");
      await _chord(tester, LogicalKeyboardKey.keyA, meta: meta);
      await _chord(tester, LogicalKeyboardKey.keyC, meta: meta);
      expect(c.clipboard, isNotNull);
      final before = c.bitmapFor("art.png")!.revision;
      await _chord(tester, LogicalKeyboardKey.keyV, meta: meta);
      expect(c.bitmapFor("art.png")!.revision, greaterThan(before));
    });

    testWidgets("$name+W closes the tab", (tester) async {
      final (c, _) = await _open(tester, "notes.txt");
      await _chord(tester, LogicalKeyboardKey.keyW, meta: meta);
      expect(c.openPaths, isNot(contains("notes.txt")));
    });

    testWidgets("$name+J duplicates a layer and Shift+E flattens", (
      tester,
    ) async {
      final (c, _) = await _open(tester, "art.png");
      await _chord(tester, LogicalKeyboardKey.keyJ, meta: meta);
      expect(c.bitmapFor("art.png")!.layers, hasLength(2));
      await _chord(tester, LogicalKeyboardKey.keyE, meta: meta, shift: true);
      expect(c.bitmapFor("art.png")!.layers, hasLength(1));
    });
  }

  testWidgets("Mod+T goes to a symbol in code", (tester) async {
    await _open(tester, "scripts/main.m");
    await tester.tap(codeField);
    await tester.pumpAndSettle();
    await _chord(tester, LogicalKeyboardKey.keyT);
    expect(find.text("Go to symbol"), findsOneWidget);
  });

  testWidgets("Mod+T transforms a picture", (tester) async {
    await _open(tester, "art.png");
    await _chord(tester, LogicalKeyboardKey.keyT);
    expect(find.text("Go to symbol"), findsNothing);
  });

  testWidgets("Mod+Z in a panel's field leaves the picture alone", (
    tester,
  ) async {
    final (c, _) = await _open(tester, "art.png");
    await _chord(tester, LogicalKeyboardKey.keyJ);
    final document = c.bitmapFor("art.png")!;
    final revision = document.revision;
    await tester.tap(find.byType(EditableText).first);
    await tester.pumpAndSettle();
    await _chord(tester, LogicalKeyboardKey.keyZ);
    await _chord(tester, LogicalKeyboardKey.keyJ);
    expect(document.revision, revision);
  });

  testWidgets("Edit > Copy takes the field's text", (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          clipboard = (call.arguments as Map)["text"] as String;
        }
        return null;
      },
    );
    final (c, _) = await _open(tester, "art.png");
    final field = find.byType(EditableText).first;
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, "abc123");
    final text = tester.widget<EditableText>(field).controller;
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    await tester.pump();
    await pickMenu(tester, "Edit", ["Copy"]);
    expect(clipboard, "abc");
    expect(c.clipboard, isNull);
  });

  testWidgets("Alt alone and F10 enter the bar", (tester) async {
    await _open(tester, "art.png");
    await tester.sendKeyEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(_barOpen(tester), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_barOpen(tester), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.pumpAndSettle();
    expect(_barOpen(tester), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Alt and F10 in another window leave the bar alone", (
    tester,
  ) async {
    final (_, host) = await _open(tester, "art.png");
    host.isFront = false;
    for (final key in [LogicalKeyboardKey.altLeft, LogicalKeyboardKey.f10]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(_barOpen(tester), isFalse, reason: key.keyLabel);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Mod+T on a locked layer does not open the symbol picker", (
    tester,
  ) async {
    await _open(tester, "art.png");
    await pickMenu(tester, "Layer", ["Lock layer"]);
    final menus = tester
        .widget<PlatformMenuStrip>(find.byType(PlatformMenuStrip))
        .menus;
    final goTo = menus
        .firstWhere((m) => m.id == "document")
        .entries
        .whereType<MenuStripSubmenu>()
        .single;
    expect(
      goTo.entries
          .whereType<MenuStripItem>()
          .firstWhere((i) => i.id == "goToSymbol")
          .shortcut,
      isNull,
    );
    final before = find.byType(EditableText).evaluate().length;
    await _chord(tester, LogicalKeyboardKey.keyT);
    expect(find.byType(EditableText).evaluate(), hasLength(before));
  });

  testWidgets("Alt held for something else does not", (tester) async {
    await _open(tester, "art.png");
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final drag = await tester.startGesture(
      const Offset(700, 450),
      kind: PointerDeviceKind.mouse,
    );
    await drag.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(_barOpen(tester), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(_barOpen(tester), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("the keys work with nothing focused", (tester) async {
    final (_, host) = await _open(tester, "art.png");
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _chord(tester, LogicalKeyboardKey.keyS);
    expect(host.saves, 1);
  });
}
