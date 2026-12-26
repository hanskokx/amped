import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in PlatformLook.values) {
    group(look.name, () {
      testWidgets("a material gives ink a place to draw", (tester) async {
        var taps = 0;
        // An app with no Material of its own under the one asked for.
        await tester.pumpWidget(
          MaterialApp(
            home: PlatformLookScope(
              look: look,
              child: PlatformMaterial(
                child: Column(
                  children: [
                    PlatformInkWell(
                      onTap: () => taps++,
                      child: const Text("well"),
                    ),
                    PlatformInkResponse(
                      onTap: () => taps++,
                      child: const Text("response"),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await press(tester, find.text("well"));
        await press(tester, find.text("response"));
        expect(taps, 2);
        expect(tester.takeException(), isNull);
      });

      testWidgets("a scaffold shows its bar and its body", (tester) async {
        await pump(
          tester,
          look,
          SizedBox(
            height: 300,
            child: PlatformScaffold(
              appBar: PlatformAppBar(title: const Text("title")),
              body: const PlatformSelectionArea(child: Text("body")),
            ),
          ),
        );
        expect(find.text("title"), findsOneWidget);
        expect(find.text("body"), findsOneWidget);
      });

      testWidgets("tabs turn the pages", (tester) async {
        await pump(
          tester,
          look,
          const SizedBox(
            height: 300,
            child: PlatformTabController(
              length: 2,
              child: Column(
                children: [
                  PlatformTabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      PlatformTab(text: "one"),
                      PlatformTab(text: "two"),
                    ],
                  ),
                  Expanded(
                    child: PlatformTabView(
                      children: [Text("first page"), Text("second page")],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        expect(find.text("first page"), findsOneWidget);
        await press(tester, find.text("two"));
        expect(find.text("second page"), findsOneWidget);
      });

      testWidgets("text can be selected and a tip is read", (tester) async {
        await pump(
          tester,
          look,
          const Column(
            children: [
              PlatformSelectableText("chosen"),
              PlatformTooltip(message: "tip", child: Text("hover")),
              PlatformScrollbar(child: Text("scrolled")),
              PlatformVerticalDivider(width: 4),
            ],
          ),
        );
        expect(find.text("chosen"), findsOneWidget);
        expect(find.byTooltip("tip"), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets("themes reach what is below them", (tester) async {
        const marker = Color(0xFF123456);
        final seen = <Color?>[];
        await pump(
          tester,
          look,
          PlatformTheme(
            data: ThemeData(primaryColor: marker),
            child: PlatformSliderTheme(
              data: const SliderThemeData(thumbColor: marker),
              child: PlatformTextSelectionTheme(
                data: const TextSelectionThemeData(cursorColor: marker),
                child: Builder(
                  builder: (context) {
                    seen
                      ..clear()
                      ..add(Theme.of(context).primaryColor)
                      ..add(SliderTheme.of(context).thumbColor)
                      ..add(TextSelectionTheme.of(context).cursorColor);
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        );
        expect(seen, [marker, marker, marker]);
      });

      testWidgets("chips and small pieces show what they are given", (
        tester,
      ) async {
        final picked = <bool>[];
        await pump(
          tester,
          look,
          Column(
            children: [
              const PlatformChip(label: Text("chip")),
              PlatformFilterChip(
                label: const Text("filter"),
                selected: false,
                onSelected: picked.add,
              ),
              const PlatformCircleAvatar(child: Text("A")),
              const PlatformInputDecorator(
                decoration: InputDecoration(labelText: "group"),
                child: Text("inside"),
              ),
              const PlatformAnimatedIcon(
                icon: AnimatedIcons.play_pause,
                progress: AlwaysStoppedAnimation(0),
              ),
            ],
          ),
        );
        await press(tester, find.text("filter"));
        expect(picked, [true]);
        expect(find.text("chip"), findsOneWidget);
        expect(find.text("group"), findsOneWidget);
      });

      testWidgets("a pull asks for a refresh", (tester) async {
        var asked = 0;
        await pump(
          tester,
          look,
          SizedBox(
            height: 400,
            child: PlatformRefreshIndicator(
              onRefresh: () async => asked++,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [Text("row")],
              ),
            ),
          ),
        );
        await tester.fling(find.text("row"), const Offset(0, 300), 1000);
        await tester.pumpAndSettle();
        expect(asked, 1);
      });

      testWidgets("menus of choices report what is picked", (tester) async {
        final done = <Object?>[];
        await pump(
          tester,
          look,
          PlatformMenuAnchor(
            menuChildren: [
              PlatformRadioMenuButton<int>(
                value: 1,
                groupValue: 0,
                onChanged: done.add,
                child: const Text("radio"),
              ),
              PlatformCheckboxMenuButton(
                value: false,
                closeOnActivate: false,
                onChanged: done.add,
                child: const Text("check"),
              ),
              PlatformMenuItemButton(
                onPressed: () => done.add("item"),
                child: const Text("item"),
              ),
            ],
            builder: (context, menu, child) => PlatformTextButton(
              onPressed: menu.open,
              child: const Text("open"),
            ),
          ),
        );
        await press(tester, find.text("open"));
        await press(tester, find.text("check"));
        await press(tester, find.text("item"));
        await press(tester, find.text("open"));
        await press(tester, find.text("radio"));
        expect(done, [true, "item", 1]);
      });

      testWidgets("a menu opened at a place returns the pick", (tester) async {
        int? chosen;
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => PlatformTextButton(
              onPressed: () async => chosen = await showPlatformMenu<int>(
                context: context,
                position: RelativeRect.fill,
                items: const [
                  PlatformPopupMenuItem(value: 7, child: Text("seven")),
                ],
              ),
              child: const Text("open"),
            ),
          ),
        );
        await press(tester, find.text("open"));
        await press(tester, find.text("seven"));
        expect(chosen, 7);
      });

      testWidgets("the licenses open", (tester) async {
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => PlatformTextButton(
              onPressed: () => showPlatformLicensePage(
                context: context,
                applicationName: "Named",
              ),
              child: const Text("open"),
            ),
          ),
        );
        await press(tester, find.text("open"));
        expect(find.byType(PlatformLicensePage), findsOneWidget);
        expect(find.text("Named"), findsOneWidget);
      });

      testWidgets("an app takes its home", (tester) async {
        await tester.pumpWidget(const PlatformApp(home: Text("home")));
        expect(find.text("home"), findsOneWidget);
      });

      testWidgets("a snack bar action runs", (tester) async {
        var ran = 0;
        await pump(
          tester,
          look,
          Builder(
            builder: (context) => PlatformTextButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text("message"),
                  action: PlatformSnackBarAction(
                    label: "act",
                    onPressed: () => ran++,
                  ),
                ),
              ),
              child: const Text("open"),
            ),
          ),
        );
        await press(tester, find.text("open"));
        await press(tester, find.text("act"));
        expect(ran, 1);
      });
    });
  }
}
