import "dart:convert";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

SkinProject _project(Map<String, String> files, {DateTime? at}) {
  final skin = SkinFiles();
  for (final MapEntry(:key, :value) in files.entries) {
    skin.write(key, utf8.encode(value), modified: at);
  }
  return SkinProject(kind: SkinKind.classic, name: "S", files: skin);
}

void main() {
  test("the fingerprint tells the files apart, not their times or order", () {
    final one = _project({"a": "1", "b": "2"}, at: DateTime(2000));
    final two = _project({"b": "2", "a": "1"}, at: DateTime(2020));
    expect(one.fingerprint, two.fingerprint);
    for (final other in [
      {"a": "1", "b": "3"},
      {"a": "1", "c": "2"},
      {"a": "1", "b": "2", "c": ""},
    ]) {
      expect(_project(other).fingerprint, isNot(one.fingerprint));
    }
    expect(
      _project({"ab": "c"}).fingerprint,
      isNot(_project({"a": "bc"}).fingerprint),
    );
  });

  test("a project file keeps what was exported and explained", () {
    final project = _project({"a": "1"});
    final read = SkinStudioFile.decode(
      SkinStudioFile(project, exported: "abc", saveExplained: true).encode(),
    )!;
    expect((read.exported, read.saveExplained), ("abc", true));
    final plain = SkinStudioFile.decode(SkinStudioFile(project).encode())!;
    expect((plain.exported, plain.saveExplained), (null, false));
  });
}
