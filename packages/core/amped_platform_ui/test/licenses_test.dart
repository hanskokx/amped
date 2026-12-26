import "dart:convert";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode("The license at $key"));
}

void main() {
  test("Roboto's license is listed, once", () async {
    registerPlatformLicenses(bundle: _Bundle());
    registerPlatformLicenses(bundle: _Bundle());
    final listed = await LicenseRegistry.licenses
        .where((entry) => entry.packages.contains("Roboto"))
        .toList();
    expect(listed, hasLength(1));
    expect(
      listed.single.paragraphs.single.text,
      contains("fonts/Roboto_LICENSE.txt"),
    );
  });
}
