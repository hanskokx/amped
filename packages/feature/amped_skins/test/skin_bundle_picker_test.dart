import "dart:io";
import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/generated/skins_localizations.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support/skins_host.dart";

Uint8List _classicZip() {
  final out = Uint8List(58);
  ByteData.sublistView(out)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, out.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 1, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  final archive = Archive()..addFile(ArchiveFile.bytes("Skin/Main.bmp", out));
  return ZipEncoder().encodeBytes(archive);
}

Uint8List _bundle(List<String> names) {
  final archive = Archive();
  for (final name in names) {
    archive.addFile(ArchiveFile.bytes("$name.wsz", _classicZip()));
  }
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  final l10n = lookupSkinsLocalizations(const Locale("en"));
  late Directory temp;
  late TestSkinsHost host;

  setUp(
    () => temp = Directory.systemTemp.createTempSync("amped_bundle_picker"),
  );
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> realDelay(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets("lists a bundle's skins and puts on the one clicked", (
    tester,
  ) async {
    await tester.runAsync(() async {
      host = await TestSkinsHost.create(temp);
      await host.skins.importArchive(
        _bundle(["One", "Two"]),
        fileName: "Pack.zip",
      );
    });
    var done = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SkinBundlePicker(
            skins: host.skins,
            previewer: host.previewer,
            onDone: () => done++,
          ),
        ),
      ),
    );
    await realDelay(tester);

    expect(find.text(l10n.skinBundleCount(2)), findsOneWidget);
    expect(find.text(l10n.skinBundleHintClick), findsOneWidget);
    // The window's title bar names it, so the picker doesn't.
    expect(find.text(l10n.skinBundleHeading), findsNothing);
    Finder check(String name) => find.descendant(
      of: find.ancestor(
        of: find.text(name),
        matching: find.byType(PlatformInkWell),
      ),
      matching: find.byIcon(Icons.check_circle),
    );
    expect(check("One"), findsOneWidget);
    expect(check("Two"), findsNothing);
    expect(find.text("One"), findsOneWidget);
    expect(host.skins.active.name, "One");

    await tester.tap(find.text("Two"));
    await realDelay(tester);
    expect(host.skins.active.name, "Two");
    expect(check("Two"), findsOneWidget);
    expect(check("One"), findsNothing);

    await tester.tap(find.text(l10n.skinBundleDone));
    expect(done, 1);
  });
}
