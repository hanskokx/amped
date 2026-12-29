import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a text is centered down its box only where the original does", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("text_valign");
    addTearDown(() => dir.deleteSync(recursive: true));
    const values = [null, "center", "bottom", "top", "middle"];
    final texts = [
      for (final (i, value) in values.indexed)
        [
          '<text x="0" y="${i * 40}" w="100" h="40" text="Title"',
          'fontsize="16"',
          if (value != null) 'valign="$value"',
          "/>",
        ].join(" "),
    ];
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="100" h="200">
    ${texts.join("\n")}
  </layout>
</container>
</WasabiXML>''');
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(Directory(dir.path)),
    ))!;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 100,
            height: 200,
            child: WasabiLayoutView(
              skin: skin,
              host: FakeHost(),
              container: "main",
              layout: skin.container("main")!.layout("normal")!,
            ),
          ),
        ),
      ),
    );
    final tops = [
      for (final paint in tester.widgetList<CustomPaint>(
        find.byType(CustomPaint),
      ))
        if ("${paint.painter.runtimeType}" == "_TextPainter")
          // The painter is private to the view; only its origin is read.
          // ignore: avoid_dynamic_calls
          ((paint.painter! as dynamic).origin as Offset).dy,
    ];
    // A 12 point line in a 40 pixel box is centered at 14. `middle` is not
    // a value the original knows, so that text stays at the top.
    expect(tops, [14, 14, 14, 0, 0]);
  });
}
