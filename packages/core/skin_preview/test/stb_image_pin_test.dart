import "dart:convert";
import "dart:io";

import "package:test/test.dart";

void main() {
  test("the stb_image pin is a commit-pinned file and a checksum", () {
    final pin =
        jsonDecode(
              File(
                "../../../native/skin_preview/stb_image.json",
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    expect(
      pin["url"],
      startsWith("https://raw.githubusercontent.com/"),
    );
    expect(
      pin["url"],
      matches(RegExp(r"/[0-9a-f]{40}/")),
      reason: "the URL must name a commit, not a branch or tag",
    );
    expect(pin["sha256"], matches(RegExp(r"^[0-9a-f]{64}$")));
    expect(pin["version"], matches(RegExp(r"^\d+\.\d+$")));
  });
}
