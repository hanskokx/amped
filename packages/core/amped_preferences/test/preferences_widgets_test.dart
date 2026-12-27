import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Material(child: child)),
);

void main() {
  testWidgets("PrefsHeading shows its text and its hint", (tester) async {
    await tester.pumpWidget(
      _app(
        const PrefsHeading(
          icon: Icons.settings,
          text: "Playback",
          hint: "How tracks play",
        ),
      ),
    );

    expect(find.text("Playback"), findsOneWidget);
    expect(find.text("How tracks play"), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });

  testWidgets("PrefsHeading has no hint line when it has no hint", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const PrefsHeading(icon: Icons.settings, text: "Playback")),
    );

    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets("a section heading is smaller than a page heading", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            PrefsHeading(icon: Icons.settings, text: "Page"),
            PrefsHeading(icon: Icons.tune, text: "Section", section: true),
          ],
        ),
      ),
    );

    expect(tester.getSize(find.byIcon(Icons.settings)).width, 24);
    expect(tester.getSize(find.byIcon(Icons.tune)).width, 20);
  });

  testWidgets("a section heading is muted while a page heading is primary", (
    tester,
  ) async {
    late ThemeData theme;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            theme = Theme.of(context);
            return const Scaffold(
              body: Material(
                child: Column(
                  children: [
                    PrefsHeading(icon: Icons.settings, text: "Page"),
                    PrefsHeading(
                      icon: Icons.tune,
                      text: "Section",
                      section: true,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    final page = tester.widget<Icon>(find.byIcon(Icons.settings));
    final section = tester.widget<Icon>(find.byIcon(Icons.tune));
    expect(page.color, theme.colorScheme.primary);
    expect(section.color, theme.hintColor);
  });

  testWidgets("PreferencesGroup puts its heading above its card", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const PreferencesGroup(
          icon: Icons.tune,
          title: "Playback",
          child: Text("Resume"),
        ),
      ),
    );

    expect(find.text("Playback"), findsOneWidget);
    expect(find.text("Resume"), findsOneWidget);
    expect(find.byType(Card), findsOneWidget);
  });

  testWidgets("PreferencesGroup's heading is section-styled", (tester) async {
    await tester.pumpWidget(
      _app(
        const PreferencesGroup(
          icon: Icons.tune,
          title: "Playback",
          child: SizedBox(),
        ),
      ),
    );

    final heading = tester.widget<PrefsHeading>(find.byType(PrefsHeading));
    expect(heading.section, isTrue);
    expect(tester.getSize(find.byIcon(Icons.tune)).width, 20);
  });

  testWidgets("PrefsToggle reports the new value", (tester) async {
    bool? changed;
    await tester.pumpWidget(
      _app(
        PrefsToggle(
          icon: Icons.volume_up,
          title: "Crossfade",
          subtitle: "Between tracks",
          value: false,
          onChanged: (v) => changed = v,
        ),
      ),
    );

    expect(find.text("Between tracks"), findsOneWidget);
    await tester.tap(find.text("Crossfade"));
    expect(changed, isTrue);
  });

  testWidgets("a PrefsToggle without a callback is off and can't be changed", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const PrefsToggle(
          icon: Icons.volume_up,
          title: "Crossfade",
          value: true,
          onChanged: null,
        ),
      ),
    );

    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.onChanged, isNull);
  });

  testWidgets("PrefsOptionBox draws a thicker outline when selected", (
    tester,
  ) async {
    BoxBorder? borderOf(WidgetTester t) {
      final box = t.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(PrefsOptionBox),
          matching: find.byType(DecoratedBox),
        ),
      );
      return (box.decoration as BoxDecoration).border;
    }

    await tester.pumpWidget(_app(const PrefsOptionBox(child: SizedBox())));
    expect((borderOf(tester)! as Border).top.width, 1);

    await tester.pumpWidget(
      _app(const PrefsOptionBox(selected: true, child: SizedBox())),
    );
    expect((borderOf(tester)! as Border).top.width, 2);
  });

  testWidgets("PrefsRadio picks its value in a RadioGroup", (tester) async {
    String? picked;
    await tester.pumpWidget(
      _app(
        RadioGroup<String>(
          groupValue: "a",
          onChanged: (v) => picked = v,
          child: const Column(
            children: [
              PrefsRadio<String>(
                icon: Icons.looks_one,
                value: "a",
                selected: true,
                title: "First",
              ),
              PrefsRadio<String>(
                icon: Icons.looks_two,
                value: "b",
                selected: false,
                title: "Second",
                subtitle: "The other",
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text("The other"), findsOneWidget);
    await tester.tap(find.text("Second"));
    expect(picked, "b");
  });

  testWidgets("a disabled PrefsRadio does not pick", (tester) async {
    String? picked;
    await tester.pumpWidget(
      _app(
        RadioGroup<String>(
          groupValue: "a",
          onChanged: (v) => picked = v,
          child: const PrefsRadio<String>(
            icon: Icons.looks_two,
            value: "b",
            selected: false,
            title: "Second",
            enabled: false,
          ),
        ),
      ),
    );

    await tester.tap(find.text("Second"));
    expect(picked, isNull);
  });

  group("PreferencesPageHeader", () {
    testWidgets("shows its icon, its name and its hint", (tester) async {
      await tester.pumpWidget(
        _app(
          const PreferencesPageHeader(
            icon: Icons.movie_outlined,
            text: "Video",
            hint: "The video window",
          ),
        ),
      );

      expect(find.text("Video"), findsOneWidget);
      expect(find.text("The video window"), findsOneWidget);
      expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
    });

    testWidgets("has no hint line when it has no hint", (tester) async {
      await tester.pumpWidget(
        _app(
          const PreferencesPageHeader(
            icon: Icons.movie_outlined,
            text: "Video",
          ),
        ),
      );

      expect(find.byType(Text), findsOneWidget);
    });

    testWidgets("its icon is page-sized and primary-coloured", (
      tester,
    ) async {
      late ThemeData theme;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              theme = Theme.of(context);
              return const Scaffold(
                body: Material(
                  child: PreferencesPageHeader(
                    icon: Icons.movie_outlined,
                    text: "Video",
                  ),
                ),
              );
            },
          ),
        ),
      );

      final icon = tester.widget<Icon>(find.byIcon(Icons.movie_outlined));
      expect(icon.size, 24);
      expect(icon.color, theme.colorScheme.primary);
    });

    testWidgets("can carry a trailing action", (tester) async {
      var launched = 0;
      await tester.pumpWidget(
        _app(
          PreferencesPageHeader(
            icon: Icons.graphic_eq,
            text: "Visualizations",
            trailing: TextButton(
              onPressed: () => launched++,
              child: const Text("Launch Vis Studio"),
            ),
          ),
        ),
      );

      expect(find.text("Launch Vis Studio"), findsOneWidget);
      await tester.tap(find.text("Launch Vis Studio"));
      expect(launched, 1);
    });
  });

  group("PreferencesGroupView", () {
    final toggle = PreferenceToggle(
      id: "autoResume",
      label: "Resume automatically",
      subtitle: "Pick up where you left off",
      icon: Icons.restore,
      value: false,
      onChanged: (_) {},
    );

    testWidgets("shows a toggle's label, subtitle and state", (tester) async {
      await tester.pumpWidget(
        _app(
          PreferencesGroupView(
            group: PreferenceGroup(
              id: "audiobooksAndPodcasts",
              title: "Audiobooks and Podcasts",
              icon: Icons.podcasts,
              items: [toggle],
            ),
          ),
        ),
      );

      expect(find.text("Audiobooks and Podcasts"), findsOneWidget);
      expect(find.text("Resume automatically"), findsOneWidget);
      expect(find.text("Pick up where you left off"), findsOneWidget);
      // On the desktop a toggle is a compact checkbox row, as on the System
      // Tray page.
      final tile = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );
      expect(tile.value, isFalse);
      expect(tile.dense, isTrue);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.byIcon(Icons.restore), findsOneWidget);
    });

    testWidgets("changes a toggle through its callback", (tester) async {
      bool? changed;
      await tester.pumpWidget(
        _app(
          PreferencesGroupView(
            group: PreferenceGroup(
              id: "playback",
              title: "Playback",
              icon: Icons.play_circle_outline,
              items: [
                PreferenceToggle(
                  id: "crossfade",
                  label: "Crossfade",
                  value: false,
                  onChanged: (v) => changed = v,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text("Crossfade"));
      expect(changed, isTrue);
    });

    testWidgets("shows a choice as one radio per value", (tester) async {
      String? picked;
      await tester.pumpWidget(
        _app(
          PreferencesGroupView(
            group: PreferenceGroup(
              id: "videos",
              title: "Videos",
              icon: Icons.movie_outlined,
              items: [
                PreferenceChoice<String>(
                  id: "videoSort",
                  label: "Sort by",
                  value: "name",
                  values: const ["name", "watched", "aired"],
                  labelOf: (v) => "Sort ${v.toUpperCase()}",
                  onChanged: (v) => picked = v,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text("Sort by"), findsOneWidget);
      expect(find.text("Sort NAME"), findsOneWidget);
      expect(find.text("Sort AIRED"), findsOneWidget);
      await tester.tap(find.text("Sort AIRED"));
      expect(picked, "aired");
    });

    testWidgets("a choice can carry a null value", (tester) async {
      String? picked;
      await tester.pumpWidget(
        _app(
          PreferencesGroupView(
            group: PreferenceGroup(
              id: "music",
              title: "Music",
              icon: Icons.music_note_outlined,
              items: [
                PreferenceChoice<String?>(
                  id: "musicSortColumn",
                  label: "Sort by",
                  value: null,
                  values: const <String?>[null, "artist"],
                  labelOf: (v) => v ?? "As in the library",
                  onChanged: (v) => picked = v,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text("As in the library"), findsOneWidget);
      await tester.tap(find.text("artist"));
      expect(picked, "artist");
    });

    group("in the System Tray style", () {
      PreferenceGroup group(List<PreferenceItem> items) => PreferenceGroup(
        id: "g",
        title: "Group",
        icon: Icons.tune,
        items: items,
      );

      Future<void> pump(WidgetTester tester, PreferenceGroup group) =>
          tester.pumpWidget(_app(PreferencesGroupView(group: group)));

      PreferenceChoice<String> choice({
        IconData? Function(String)? iconOf,
        String? Function(String)? subtitleOf,
        String value = "a",
      }) => PreferenceChoice<String>(
        id: "c",
        label: "Mode",
        value: value,
        values: const ["a", "b", "c"],
        labelOf: (v) => "Option $v",
        subtitleOf: subtitleOf,
        iconOf: iconOf,
        onChanged: (_) {},
      );

      testWidgets("the chosen row is set in from the card's edge, rounded", (
        tester,
      ) async {
        await pump(tester, group([choice()]));

        final card = tester.getRect(find.byType(Card));
        final row = tester.getRect(find.byType(RadioListTile<Object?>).first);
        expect(row.left - card.left, greaterThanOrEqualTo(8));
        expect(card.right - row.right, greaterThanOrEqualTo(8));
        final tile = tester.widget<RadioListTile<Object?>>(
          find.byType(RadioListTile<Object?>).first,
        );
        expect(tile.shape, isA<RoundedRectangleBorder>());
      });

      testWidgets("is one card whose rows are flat, with no box per item", (
        tester,
      ) async {
        await pump(
          tester,
          group([
            choice(),
            PreferenceToggle(
              id: "t",
              label: "Toggle",
              value: true,
              onChanged: (_) {},
            ),
          ]),
        );

        expect(find.byType(Card), findsOneWidget);
        expect(find.byType(PrefsOptionBox), findsNothing);
      });

      testWidgets("marks the picked radio selected and shows each hint", (
        tester,
      ) async {
        await pump(
          tester,
          group([choice(value: "b", subtitleOf: (v) => "About $v")]),
        );

        final tiles = tester
            .widgetList<RadioListTile<Object?>>(
              find.byType(RadioListTile<Object?>),
            )
            .toList();
        expect(tiles.map((t) => t.selected), [false, true, false]);
        expect(find.text("About a"), findsOneWidget);
        expect(find.text("About c"), findsOneWidget);
      });

      testWidgets("shows a radio's icon only when every value has its own", (
        tester,
      ) async {
        await pump(
          tester,
          group([
            choice(
              iconOf: (v) => switch (v) {
                "a" => Icons.looks_one,
                "b" => Icons.looks_two,
                _ => Icons.looks_3,
              },
            ),
          ]),
        );
        expect(find.byIcon(Icons.looks_two), findsOneWidget);

        // Only some values with a picture: none is shown.
        await pump(
          tester,
          group([choice(iconOf: (v) => v == "a" ? Icons.looks_one : null)]),
        );
        expect(find.byIcon(Icons.looks_one), findsNothing);
      });

      testWidgets("sets a dependent toggle in beneath its parent", (
        tester,
      ) async {
        await pump(
          tester,
          group([
            PreferenceToggle(
              id: "parent",
              label: "Parent",
              value: true,
              onChanged: (_) {},
            ),
            const PreferenceToggle(
              id: "child",
              label: "Child",
              value: true,
              indented: true,
              onChanged: null,
            ),
          ]),
        );

        final parent = tester.getTopLeft(find.text("Parent")).dx;
        final child = tester.getTopLeft(find.text("Child")).dx;
        expect(child - parent, 24);
        // A dependent that cannot be changed is shown disabled.
        expect(
          tester
              .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
              .map((t) => t.onChanged == null),
          [false, true],
        );
        // Toggles run on without a divider between them.
        expect(find.byType(Divider), findsNothing);
      });

      testWidgets("divides a choice from the items around it", (tester) async {
        await pump(
          tester,
          group([
            PreferenceToggle(
              id: "t",
              label: "Toggle",
              value: true,
              onChanged: (_) {},
            ),
            choice(),
          ]),
        );

        expect(find.byType(Divider), findsOneWidget);
      });
    });

    testWidgets("shows an action and takes it when tapped", (tester) async {
      var pressed = 0;
      await tester.pumpWidget(
        _app(
          PreferencesGroupView(
            group: PreferenceGroup(
              id: "sources",
              title: "Media Sources",
              icon: Icons.dns_outlined,
              items: [
                PreferenceAction(
                  id: "manageSources",
                  label: "Manage sources",
                  subtitle: "Add or edit a server",
                  icon: Icons.dns_outlined,
                  onPressed: () => pressed++,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text("Manage sources"), findsOneWidget);
      expect(find.text("Add or edit a server"), findsOneWidget);
      await tester.tap(find.text("Manage sources"));
      expect(pressed, 1);
    });
  });

  testWidgets("a choice keeps its toggle; the divider falls after it", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        PreferencesGroupView(
          group: PreferenceGroup(
            id: "sorting",
            title: "Sorting",
            icon: Icons.sort,
            items: [
              PreferenceChoice<String?>(
                id: "sort",
                label: "Sort by",
                value: null,
                values: const <String?>[null, "artist"],
                labelOf: (v) => v ?? "Default",
                onChanged: (_) {},
              ),
              PreferenceToggle(
                id: "ascending",
                label: "Ascending",
                value: true,
                onChanged: (_) {},
              ),
              PreferenceToggle(
                id: "hide",
                label: "Hide listened to",
                value: false,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    // Between "Ascending" and what follows, and nowhere else.
    expect(find.byType(Divider), findsOneWidget);
    final divider = tester.getTopLeft(find.byType(Divider)).dy;
    expect(
      divider,
      greaterThan(tester.getBottomLeft(find.text("Ascending")).dy),
    );
    expect(
      divider,
      lessThan(tester.getTopLeft(find.text("Hide listened to")).dy),
    );
  });

  testWidgets("a segmented control sits in a row and picks a value", (
    tester,
  ) async {
    bool? picked;
    await tester.pumpWidget(
      _app(
        PreferencesGroupView(
          group: PreferenceGroup(
            id: "sorting",
            title: "Sorting",
            icon: Icons.sort,
            items: [
              PreferenceChoice<String?>(
                id: "sort",
                label: "Sort by",
                value: null,
                values: const <String?>[null, "artist"],
                labelOf: (v) => v ?? "Default",
                onChanged: (_) {},
              ),
              PreferenceSegmented<bool>(
                id: "order",
                label: "Order",
                value: true,
                values: const [true, false],
                labelOf: (up) => up ? "Ascending" : "Descending",
                onChanged: (v) => picked = v,
              ),
              PreferenceToggle(
                id: "hide",
                label: "Hide listened to",
                value: false,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    // The label is at the start of the row, the control after it, and the
    // only divider is after the control.
    expect(
      tester.getTopLeft(find.text("Order")).dx,
      lessThan(tester.getTopLeft(find.text("Ascending")).dx),
    );
    expect(find.byType(Divider), findsOneWidget);
    await tester.tap(find.text("Descending"));
    await tester.pump();
    expect(picked, isFalse);
  });

  group("MobilePreferencesGroupView", () {
    testWidgets("shows a toggle as a switch in a card", (tester) async {
      bool? changed;
      await tester.pumpWidget(
        _app(
          MobilePreferencesGroupView(
            group: PreferenceGroup(
              id: "playback",
              title: "Playback",
              icon: Icons.play_circle_outline,
              items: [
                PreferenceToggle(
                  id: "crossfade",
                  label: "Crossfade",
                  subtitle: "Between tracks",
                  value: false,
                  onChanged: (v) => changed = v,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text("Playback"), findsOneWidget);
      expect(find.byType(Card), findsOneWidget);
      expect(find.text("Between tracks"), findsOneWidget);
      await tester.tap(find.text("Crossfade"));
      expect(changed, isTrue);
    });

    PreferenceGroup groupOf(int toggles) => PreferenceGroup(
      id: "playback",
      title: "Playback",
      icon: Icons.play_circle_outline,
      items: [
        for (var i = 0; i < toggles; i++)
          PreferenceToggle(
            id: "t$i",
            label: "Toggle $i",
            value: false,
            onChanged: (_) {},
          ),
      ],
    );

    testWidgets("a long group's heading folds the card away and brings it "
        "back", (tester) async {
      await tester.pumpWidget(
        _app(MobilePreferencesGroupView(group: groupOf(6))),
      );
      expect(find.text("Toggle 0"), findsOneWidget);

      // The heading's text sits behind an IgnorePointer, so the fold button
      // is the PlatformInkWell filling the heading behind it — the first one on the
      // page, the heading coming before the card.
      final fold = find.byType(PlatformInkWell).first;
      await tester.tap(fold);
      await tester.pumpAndSettle();
      expect(find.text("Toggle 0"), findsNothing);
      expect(find.text("Playback"), findsOneWidget);

      await tester.tap(fold);
      await tester.pumpAndSettle();
      expect(find.text("Toggle 0"), findsOneWidget);
    });

    testWidgets("a short group's heading is plain: nothing folds", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(MobilePreferencesGroupView(group: groupOf(2))),
      );
      expect(find.byIcon(Icons.unfold_less), findsNothing);

      await tester.tap(find.text("Playback"));
      await tester.pumpAndSettle();
      expect(find.text("Toggle 0"), findsOneWidget);
    });

    testWidgets("a choice's rows are set in from the card's edge", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          MobilePreferencesGroupView(
            group: PreferenceGroup(
              id: "music",
              title: "Music",
              icon: Icons.music_note_outlined,
              items: [
                PreferenceChoice<String>(
                  id: "c",
                  label: "Sort by",
                  value: "a",
                  values: const ["a", "b"],
                  labelOf: (v) => "Option $v",
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      final card = tester.getRect(find.byType(Card));
      final row = tester.getRect(find.byType(RadioListTile<Object?>).first);
      expect(row.left - card.left, greaterThanOrEqualTo(8));
      expect(card.right - row.right, greaterThanOrEqualTo(8));
    });

    testWidgets("shows a choice as one radio per value", (tester) async {
      String? picked;
      await tester.pumpWidget(
        _app(
          MobilePreferencesGroupView(
            group: PreferenceGroup(
              id: "music",
              title: "Music",
              icon: Icons.music_note_outlined,
              items: [
                PreferenceChoice<String>(
                  id: "musicSortColumn",
                  label: "Sort by",
                  value: "a",
                  values: const ["a", "b"],
                  labelOf: (v) => "Value ${v.toUpperCase()}",
                  onChanged: (v) => picked = v,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text("Sort by"), findsOneWidget);
      await tester.tap(find.text("Value B"));
      expect(picked, "b");
    });
  });

  testWidgets("PreferencesGroupsPage shows its header over its groups", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const PreferencesGroupsPage(
          icon: Icons.graphic_eq,
          title: "Audio",
          hint: "How audio plays",
          groups: [
            PreferenceGroup(
              id: "one",
              title: "First",
              icon: Icons.looks_one,
              items: [],
            ),
            PreferenceGroup(
              id: "two",
              title: "Second",
              icon: Icons.looks_two,
              items: [],
            ),
          ],
        ),
      ),
    );

    expect(find.text("Audio"), findsOneWidget);
    expect(find.text("How audio plays"), findsOneWidget);
    expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
    expect(find.text("First"), findsOneWidget);
    expect(find.text("Second"), findsOneWidget);
    expect(find.byType(PreferencesGroupView), findsNWidgets(2));
  });
}
