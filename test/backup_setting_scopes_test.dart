import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("every key in the source is classified", () {
    // The prefixes settings are named with.
    final literal = RegExp(
      r'"((?:amped\.|downloads\.(?:settings|queue|pending)|wasabi\.private\.)'
      r'[^"$]*)',
    );
    final sources = [
      Directory("lib"),
      for (final layer in Directory("packages").listSync())
        for (final package in (layer as Directory).listSync())
          Directory("${package.path}/lib"),
    ];

    final unlisted = <String>{
      for (final folder in sources.where((folder) => folder.existsSync()))
        for (final file in folder.listSync(recursive: true).whereType<File>())
          if (file.path.endsWith(".dart"))
            for (final match in literal.allMatches(file.readAsStringSync()))
              if (settingScope(match[1]!) == null) match[1]!,
    };

    expect(unlisted, isEmpty, reason: "add them to setting_scopes.dart");
  });
}
