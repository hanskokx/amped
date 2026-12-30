import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

Future<void> pumpStart(
  WidgetTester tester,
  FakeHost host, {
  Size size = const Size(1100, 720),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: SkinStudioFlow(controller: null, host: host)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("a project opens over a focused button without an error", (
    tester,
  ) async {
    final host = FakeHost();
    await pumpStart(tester, host);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()));

    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SkinStudioFlow(controller: c, host: host),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets("offers a classic skin first and starts either kind", (
    tester,
  ) async {
    final host = FakeHost();
    await pumpStart(tester, host);

    expect(find.text("Recommended"), findsOneWidget);
    expect(find.text("Advanced"), findsOneWidget);
    expect(find.textContaining("cannot be converted back"), findsOneWidget);
    expect(
      tester.getTopLeft(find.text("New classic skin")).dy,
      lessThan(tester.getTopLeft(find.text("New modern skin")).dy),
    );
    await tester.tap(find.text("New classic skin"));
    await tester.tap(find.text("New modern skin"));
    await tester.tap(find.text("Open a skin file..."));
    await tester.tap(find.text("Open a folder..."));
    await tester.pumpAndSettle();

    expect(host.creates, [SkinKind.classic, SkinKind.modern]);
    expect((host.opens, host.folderOpens), (1, 1));
    expect(find.text("Skins you open or save show up here."), findsOneWidget);
    expect(find.textContaining("Could not open"), findsNothing);
  });

  testWidgets("lists recent skins, latest first, and reopens one", (
    tester,
  ) async {
    final host = FakeHost();
    final recents = RecentSkins(host.store);
    await recents.add(
      const RecentSkin(path: "/skins/Old.wsz", kind: SkinKind.classic),
    );
    await recents.add(
      const RecentSkin(path: "/work/New.ampskin", kind: SkinKind.modern),
    );
    await pumpStart(tester, host);

    expect(
      tester.getTopLeft(find.text("New.ampskin")).dy,
      lessThan(tester.getTopLeft(find.text("Old.wsz")).dy),
    );
    expect(find.text("Classic skin · /skins"), findsOneWidget);
    await tester.tap(find.text("Old.wsz"));
    await tester.pumpAndSettle();

    expect(host.opened, ["/skins/Old.wsz"]);
  });

  testWidgets("says when File > Open recent cannot open a skin", (
    tester,
  ) async {
    final host = FakeHost();
    await RecentSkins(host.store).add(
      const RecentSkin(path: "/skins/Old.wsz", kind: SkinKind.classic),
    );
    await pumpStart(tester, host);
    host.failure = "Old.wsz";
    await pickMenu(tester, "File", ["Open recent", "Old.wsz"]);
    expect(find.textContaining("Could not open Old.wsz"), findsOneWidget);
  });

  testWidgets("says when a recent skin is gone, and drops it when asked", (
    tester,
  ) async {
    final host = FakeHost()
      ..gone.add("/skins/Old.wsz")
      ..failure = "Old.wsz";
    await RecentSkins(host.store).add(
      const RecentSkin(path: "/skins/Old.wsz", kind: SkinKind.classic),
    );
    await pumpStart(tester, host);

    expect(find.text("Classic skin · Not found"), findsOneWidget);
    await tester.tap(find.text("Old.wsz"));
    await tester.pumpAndSettle();
    expect(find.textContaining("Could not open Old.wsz"), findsOneWidget);

    await tester.tap(find.byTooltip("Remove Old.wsz from recent skins"));
    await tester.pumpAndSettle();
    expect(find.text("Old.wsz"), findsNothing);
    expect(RecentSkins(host.store).all, isEmpty);
  });

  testWidgets("fills a window that does not size it", (tester) async {
    tester.view
      ..physicalSize = const Size(1100, 720)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topCenter,
          child: SkinStudioFlow(controller: null, host: FakeHost()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(
        find
            .descendant(
              of: find.byType(SkinStudioFlow),
              matching: find.byType(Material),
            )
            .first,
      ),
      const Size(1100, 720),
    );
  });

  testWidgets("fits a narrow window in one column", (tester) async {
    await pumpStart(tester, FakeHost(), size: const Size(500, 400));

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text("Recent")).dy,
      greaterThan(tester.getTopLeft(find.text("Start")).dy),
    );
  });

  test(
    "keeps the latest few skins, once each, and skips bad entries",
    () async {
      final store = FakeHost().store;
      final recents = RecentSkins(store);
      for (var i = 0; i < 12; i++) {
        await recents.add(RecentSkin(path: "/s/$i", kind: SkinKind.classic));
      }
      await recents.add(const RecentSkin(path: "/s/5", kind: SkinKind.modern));

      expect(recents.all, hasLength(RecentSkins.limit));
      expect(recents.all.first.kind, SkinKind.modern);
      expect(recents.all.where((s) => s.path == "/s/5"), hasLength(1));

      await store.setStringList(RecentSkins.storeKey, [
        "not json",
        '{"path":"/a","kind":"future"}',
        "[]",
        r'{"path":"C:\\skins\\A.wsz","kind":"classic"}',
      ]);
      expect(recents.all.single.name, "A.wsz");
      expect(recents.all.single.folder, r"C:\skins");
      expect(
        const RecentSkin(path: "bare", kind: SkinKind.classic).folder,
        isEmpty,
      );
    },
  );
}
