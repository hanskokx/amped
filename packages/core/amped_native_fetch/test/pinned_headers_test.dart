import "dart:convert";
import "dart:io";

import "package:test/test.dart";

void main() {
  // Every pin a build hook fetches by, and where it lives.
  final pins = <String, File>{
    "miniaudio": File("../pcm_decoder/hook/miniaudio.json"),
    "stb_image": File("../../../native/skin_preview/stb_image.json"),
  };

  for (final entry in pins.entries) {
    test("the ${entry.key} pin is a commit-pinned file and a checksum", () {
      final pin =
          jsonDecode(entry.value.readAsStringSync()) as Map<String, Object?>;
      expect(pin["url"], startsWith("https://raw.githubusercontent.com/"));
      expect(
        pin["url"],
        matches(RegExp(r"/[0-9a-f]{40}/")),
        reason: "the URL must name a commit, not a branch or tag",
      );
      expect(pin["sha256"], matches(RegExp(r"^[0-9a-f]{64}$")));
      expect(pin["version"], matches(RegExp(r"^\d+(\.\d+)+$")));
    });
  }
}
