import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Material(child: child)),
);

const _stops = [
  PreferenceStop(label: "Low", detail: "small", hint: "Small files."),
  PreferenceStop(label: "Mid", hint: "A balance."),
  PreferenceStop(label: "High", hint: "Big files."),
];

void main() {
  testWidgets("a slider shows every stop's label and the picked hint", (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        PreferenceStopSlider(
          PreferenceSlider(
            id: "q",
            label: "Quality",
            valueLabel: "Mid",
            stops: _stops,
            index: 1,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    for (final label in ["Low", "High", "small"]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text("Mid"), findsNWidgets(2), reason: "stop and value");
    expect(find.text("A balance."), findsOneWidget);
    expect(find.text("Small files."), findsNothing);
  });

  testWidgets("tapping a stop's label or dragging picks it", (tester) async {
    var picked = 1;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => PreferenceStopSlider(
            PreferenceSlider(
              id: "q",
              label: "Quality",
              stops: _stops,
              index: picked,
              onChanged: (index) => set(() => picked = index),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("High"));
    await tester.pumpAndSettle();
    expect(picked, 2);
    await tester.drag(find.byType(Slider), const Offset(-1000, 0));
    await tester.pumpAndSettle();
    expect(picked, 0);
  });

  testWidgets("a read-only slider ignores taps", (tester) async {
    await tester.pumpWidget(
      _app(
        const PreferenceStopSlider(
          PreferenceSlider(
            id: "q",
            label: "Quality",
            stops: _stops,
            index: 1,
            onChanged: null,
          ),
        ),
      ),
    );
    await tester.tap(find.text("High"));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
  });

  testWidgets("a pill segmented item picks on tap, on both platforms", (
    tester,
  ) async {
    var picked = true;
    PreferenceSegmented<bool> item() => PreferenceSegmented<bool>(
      id: "mode",
      label: "Bitrate",
      value: picked,
      values: const [true, false],
      pill: true,
      labelOf: (v) => v ? "Variable" : "Constant",
      onChanged: (v) => picked = v,
    );
    await tester.pumpWidget(
      _app(
        PreferencesGroupView(
          group: PreferenceGroup(
            id: "g",
            title: "G",
            icon: Icons.tune,
            items: [item()],
          ),
        ),
      ),
    );
    expect(find.byType(SegmentedButton<Object?>), findsNothing);
    await tester.tap(find.text("Constant"));
    expect(picked, isFalse);
  });
}
