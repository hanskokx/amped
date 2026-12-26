import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_library_browser/src/widgets/cover_grid.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  testWidgets("a tile with no picture is as square as one with", (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            // Room for three, each narrower than the size asked for.
            width: 280,
            height: 400,
            child: CoverGrid(
              colors: const PlEditConfig(),
              controller: controller,
              loader: null,
              scrollbar: (_) => const SizedBox(),
              items: [
                for (final name in ["Christmas", "Vinyl", "Jazz", "News"])
                  CoverItem(
                    key: name,
                    title: name,
                    subtitle: "",
                    coverPath: name,
                    picked: false,
                    onTap: () {},
                    onPlay: () {},
                    onMenu: () {},
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final cover = tester.getSize(
      find
          .ancestor(of: find.text("C"), matching: find.byType(ColoredBox))
          .first,
    );
    expect(cover.height, moreOrLessEquals(cover.width, epsilon: 0.01));
  });
}
