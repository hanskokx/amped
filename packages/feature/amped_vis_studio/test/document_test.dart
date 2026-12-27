import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  StudioDocument make({String name = "Mine"}) => StudioDocument(
    source: FakeBackend.sourceFor(name),
    label: "x.ampvis",
  );

  test("is named after its preset until it has a file name", () {
    final document = make(name: "Warp Speed");
    addTearDown(document.dispose);
    expect(document.stem, "warp_speed");
    document.code.text = FakeBackend.sourceFor("Other One");
    expect(document.stem, "other_one");
    expect(document.rename("my file"), isTrue);
    expect(document.stem, "my file");
    expect(document.label, "my file.ampvis");
    // Changing the preset's name leaves the file's alone.
    document.code.text = FakeBackend.sourceFor("Third");
    expect(document.stem, "my file");
  });

  test("its tab takes the file's name once it is renamed", () {
    final document = make(name: "Seraph");
    addTearDown(document.dispose);
    expect(document.title, "Seraph");
    document.rename("Angel");
    expect(document.title, "Angel");
  });

  test("its tab keeps the preset's name for a file called the same", () {
    final document = StudioDocument(
      source: FakeBackend.sourceFor("Warp Speed"),
      label: "warp_speed.ampvis",
      file: "warp_speed.ampvis",
    );
    addTearDown(document.dispose);
    expect(document.title, "Warp Speed");
  });

  test("a name typed with its extension is taken without it", () {
    final document = StudioDocument(source: "x", label: "a.ampvis");
    addTearDown(document.dispose);
    document.rename("b.ampvis");
    expect(document.label, "b.ampvis");
    expect(document.stem, "b");
  });

  test("is unsaved when its text, or what it tracks, changed", () {
    final document = make();
    addTearDown(document.dispose);
    expect(document.unsaved, isFalse);

    document.values["hold"] = 4;
    expect(document.unsaved, isFalse, reason: "settings aren't tracked");
    document.tracksSettings = true;
    expect(document.unsaved, isTrue);
    document.markSaved();
    expect(document.unsaved, isFalse);

    document.rename("renamed");
    expect(document.unsaved, isTrue);
    document.markSaved();
    expect(document.unsaved, isFalse);

    document.code.text = "${document.text}// a note\n";
    expect(document.unsaved, isTrue);
  });

  test("tells its listeners of a change of the text or the name", () {
    final document = make();
    addTearDown(document.dispose);
    var told = 0;
    document.addListener(() => told++);
    document.code.text = "${document.text}\n";
    expect(told, 1);
    document.rename("another");
    expect(told, 2);
    document.rename("another");
    expect(told, 2, reason: "no change");
  });

  test("makes the file name safe", () {
    final document = make();
    addTearDown(document.dispose);
    document.rename(r'a/b\c:d*e?"f<g>h|i');
    expect(document.stem, "abcdefghi");
  });
}
