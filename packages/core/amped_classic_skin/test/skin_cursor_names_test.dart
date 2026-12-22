import "package:amped_classic_skin/src/skin_cursors.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("the studio lists the cursor files the player reads", () {
    expect(
      classicCursorFiles.toSet(),
      {for (final slot in SkinCursor.values) slot.fileName},
    );
    expect(classicCursorFiles.toSet(), hasLength(classicCursorFiles.length));
  });
}
