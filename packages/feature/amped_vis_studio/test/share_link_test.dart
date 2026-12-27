import "dart:convert";
import "dart:io";

import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter_test/flutter_test.dart";

Future<List<int>> pack(List<int> bytes) async => gzip.encode(bytes);

Stream<List<int>> unpack(List<int> bytes) =>
    Stream.value(bytes).transform(gzip.decoder);

Future<String> linkOf(Object? json) async =>
    "p=${base64Url.encode(gzip.encode(utf8.encode(jsonEncode(json))))}";

void main() {
  const preset = SharedPreset(
    source: "amped-preset 1\nname: Ünï\n",
    file: "mine.ampvis",
    values: {"glow": 40},
  );

  test("a link gives back the preset it was made of", () async {
    final fragment = await ShareLink.fragment(preset, pack);
    expect(fragment, startsWith("p="));
    expect(fragment, matches(RegExp(r"^p=[A-Za-z0-9_-]+$")));

    final read = await ShareLink.read(fragment, unpack);
    expect(read?.source, preset.source);
    expect(read?.file, preset.file);
    expect(read?.values, preset.values);
  });

  test("a fragment that is not a shared preset is nothing", () async {
    expect(await ShareLink.read("", unpack), isNull);
    expect(await ShareLink.read("section-2", unpack), isNull);
  });

  test("a damaged link is refused", () async {
    final fragment = await ShareLink.fragment(preset, pack);
    for (final bad in [
      "p=",
      "p=!!!",
      fragment.substring(0, fragment.length ~/ 2),
      await linkOf([1]),
      await linkOf({"v": 1}),
      await linkOf({"v": 2, "s": "x"}),
      await linkOf({
        "v": 1,
        "s": "x",
        "c": {"a": "b"},
      }),
    ]) {
      await expectLater(
        ShareLink.read(bad, unpack),
        throwsFormatException,
        reason: bad,
      );
    }
  });

  test("a link with a preset over the limit is refused", () async {
    for (final length in [Preset.maxBytes + 1, 4 * 1024 * 1024]) {
      await expectLater(
        ShareLink.read(await linkOf({"v": 1, "s": "a" * length}), unpack),
        throwsFormatException,
      );
    }
  });
}
