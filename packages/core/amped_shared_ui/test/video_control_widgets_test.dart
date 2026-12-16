import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: child),
);

void main() {
  testWidgets("VideoButton calls back when tapped", (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        VideoButton(
          icon: const IconData(0xe000),
          label: "Play",
          onPressed: () => taps++,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel("Play"));
    expect(taps, 1);
  });

  testWidgets("a disabled VideoButton ignores taps and is dimmed", (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        VideoButton(
          icon: const IconData(0xe000),
          label: "Play",
          enabled: false,
          onPressed: () => taps++,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel("Play"));
    expect(taps, 0);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0.35);
  });

  testWidgets("a VideoButton badge shows over the icon", (tester) async {
    await tester.pumpWidget(
      _app(
        VideoButton(
          icon: const IconData(0xe000),
          label: "Back",
          badge: "10",
          onPressed: () {},
        ),
      ),
    );

    expect(find.text("10"), findsOneWidget);
  });

  testWidgets("TrackChoice shows a check only when selected", (tester) async {
    await tester.pumpWidget(
      _app(
        TrackChoice(text: "English", selected: true, onPressed: () {}),
      ),
    );
    expect(find.byType(Icon), findsOneWidget);

    await tester.pumpWidget(
      _app(
        TrackChoice(text: "English", selected: false, onPressed: () {}),
      ),
    );
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets("TrackChoice calls back, unless it cannot be chosen", (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        TrackChoice(
          text: "English",
          selected: false,
          badge: "forced",
          onPressed: () => taps++,
        ),
      ),
    );
    expect(find.text("forced"), findsOneWidget);
    await tester.tap(find.text("English"));
    expect(taps, 1);

    await tester.pumpWidget(
      _app(const TrackChoice(text: "German", selected: false, onPressed: null)),
    );
    await tester.tap(find.text("German"));
    expect(taps, 1);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0.5);
  });
}
