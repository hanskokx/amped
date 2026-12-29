import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a see-through rect is not painted", (tester) async {
    final dir = Directory.systemTemp.createTempSync("rect_alpha");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="100" h="80">
    <rect x="10" y="10" w="20" h="20" filled="1" alpha="0"/>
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
          child: WasabiLayoutView(
            skin: skin,
            layout: skin.container("main")!.layout("normal")!,
            host: FakeHost(),
            container: "main",
          ),
        ),
      ),
    );

    expect(
      find.byType(WasabiLayoutView),
      paints..rect(color: const Color(0x00FFFFFF)),
    );
  });

  testWidgets("a rect that only shapes a bare window shows black inside", (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync("rect_shape");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<?xml version="1.0"?>
<WasabiXML version="1.2">
<container id="main">
  <layout id="normal" w="100" h="80">
    <rect x="0" y="0" w="100" h="80" sysregion="1"/>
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
          child: WasabiLayoutView(
            skin: skin,
            layout: skin.container("main")!.layout("normal")!,
            host: FakeHost(),
            container: "main",
          ),
        ),
      ),
    );

    expect(
      find.byType(WasabiLayoutView),
      paints..rect(color: const Color(0xFF000000)),
    );
  });
}
