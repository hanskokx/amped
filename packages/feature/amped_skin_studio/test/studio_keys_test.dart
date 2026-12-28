import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/commands/command_state.dart";
import "package:amped_skin_studio/src/commands/studio_command_id.dart";
import "package:amped_skin_studio/src/commands/studio_keys.dart";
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

/// Each key, with Shift and Alt, that runs a command with Ctrl or Cmd.
final _keyTable = {
  (LogicalKeyboardKey.keyN, false, false): StudioCommandId.newClassic,
  (LogicalKeyboardKey.keyO, false, false): StudioCommandId.open,
  (LogicalKeyboardKey.keyW, false, false): StudioCommandId.closeTab,
  (LogicalKeyboardKey.keyS, false, false): StudioCommandId.save,
  (LogicalKeyboardKey.keyS, false, true): StudioCommandId.saveAll,
  (LogicalKeyboardKey.keyE, false, true): StudioCommandId.export,
  (LogicalKeyboardKey.keyZ, false, false): StudioCommandId.undo,
  (LogicalKeyboardKey.keyZ, true, false): StudioCommandId.redo,
  (LogicalKeyboardKey.keyX, false, false): StudioCommandId.cut,
  (LogicalKeyboardKey.keyC, false, false): StudioCommandId.copy,
  (LogicalKeyboardKey.keyV, false, false): StudioCommandId.paste,
  (LogicalKeyboardKey.keyT, false, false): StudioCommandId.transform,
  (LogicalKeyboardKey.keyF, false, false): StudioCommandId.find,
  (LogicalKeyboardKey.keyF, true, false): StudioCommandId.findInFiles,
  (LogicalKeyboardKey.keyH, true, false): StudioCommandId.findInFiles,
  (LogicalKeyboardKey.slash, false, false): StudioCommandId.toggleComment,
  (LogicalKeyboardKey.keyC, false, true): StudioCommandId.canvasSize,
  (LogicalKeyboardKey.keyU, false, false): StudioCommandId.hueSaturation,
  (LogicalKeyboardKey.keyB, true, false): StudioCommandId.compile,
  (LogicalKeyboardKey.keyB, false, false): StudioCommandId.compile,
  (LogicalKeyboardKey.keyP, false, false): StudioCommandId.goToFile,
  (LogicalKeyboardKey.keyN, true, false): StudioCommandId.addLayer,
  (LogicalKeyboardKey.keyJ, false, false): StudioCommandId.duplicateLayer,
  (LogicalKeyboardKey.keyG, false, false): StudioCommandId.group,
  (LogicalKeyboardKey.keyG, false, true): StudioCommandId.clippingMask,
  (LogicalKeyboardKey.keyI, false, false): StudioCommandId.invertMask,
  (LogicalKeyboardKey.keyE, false, false): StudioCommandId.mergeDown,
  (LogicalKeyboardKey.keyE, true, false): StudioCommandId.flatten,
  (LogicalKeyboardKey.keyA, false, false): StudioCommandId.selectAll,
  (LogicalKeyboardKey.keyD, false, false): StudioCommandId.deselect,
  (LogicalKeyboardKey.keyI, true, false): StudioCommandId.invert,
  (LogicalKeyboardKey.equal, false, false): StudioCommandId.zoomIn,
  (LogicalKeyboardKey.equal, true, false): StudioCommandId.zoomIn,
  (LogicalKeyboardKey.numpadAdd, false, false): StudioCommandId.zoomIn,
  (LogicalKeyboardKey.minus, false, false): StudioCommandId.zoomOut,
  (LogicalKeyboardKey.numpadSubtract, false, false): StudioCommandId.zoomOut,
  (LogicalKeyboardKey.digit0, false, false): StudioCommandId.zoomFit,
  (LogicalKeyboardKey.keyR, false, false): StudioCommandId.rulers,
  (LogicalKeyboardKey.semicolon, false, false): StudioCommandId.guides,
  (LogicalKeyboardKey.keyG, true, false): StudioCommandId.toggleGraphics,
  (LogicalKeyboardKey.keyP, true, false): StudioCommandId.palette,
  (LogicalKeyboardKey.keyO, true, false): StudioCommandId.outline,
};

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

  testWidgets("AltGr types on Windows rather than running a command", (
    tester,
  ) async {
    final (_, host) = await _open(tester, "art.png");
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(host.exports, isEmpty);
    expect(host.saves, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Alt pressed during a drag does not enter the bar", (
    tester,
  ) async {
    await _open(tester, "art.png");
    final drag = await tester.startGesture(
      const Offset(700, 450),
      kind: PointerDeviceKind.mouse,
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await drag.up();
    await tester.pumpAndSettle();
    expect(_barOpen(tester), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("a held key opens its dialog once, but keeps undoing", (
    tester,
  ) async {
    final (c, host) = await _open(tester, "art.png");
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(host.creates, hasLength(1));
  });

  testWidgets("every key runs its command", (tester) async {
    final ran = <StudioCommandId>[];
    final menu = MenuStripController();
    final states = <StudioCommandId, CommandState>{};
    await tester.pumpWidget(
      MaterialApp(
        home: StudioKeys(
          states: () => states,
          menu: menu,
          isFront: () => true,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    for (final entry in _keyTable.entries) {
      final (key, shift, alt) = entry.key;
      for (final mod in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
      ]) {
        states
          ..clear()
          ..[entry.value] = CommandState(() => ran.add(entry.value));
        ran.clear();
        final held = [
          mod,
          if (shift) LogicalKeyboardKey.shiftLeft,
          if (alt) LogicalKeyboardKey.altLeft,
        ];
        for (final down in held) {
          await tester.sendKeyDownEvent(down);
        }
        await tester.sendKeyEvent(key);
        for (final up in held.reversed) {
          await tester.sendKeyUpEvent(up);
        }
        expect(ran, [entry.value], reason: "${entry.value.name} $mod");
      }
    }
  });

  testWidgets("the keys work with nothing focused", (tester) async {
    final (_, host) = await _open(tester, "art.png");
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _chord(tester, LogicalKeyboardKey.keyS);
    expect(host.saves, 1);
  });
}
