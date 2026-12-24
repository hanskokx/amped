import "package:amped_code_editor/amped_code_editor.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "words are found as written unless a regular expression is asked for",
    () {
      expect(findAll("a.c abc", "a.c"), hasLength(1));
      expect(findAll("a.c abc", "a.c", regex: true), hasLength(2));
    },
  );

  test("an unfinished expression and a find of nothing find nothing", () {
    expect(findAll("(", "(", regex: true), isEmpty);
    expect(findAll("bbb", "a*", regex: true), isEmpty);
  });

  test("the replacement writes the groups of an expression", () {
    expect(
      replaceFound(
        "x=1\ny=2",
        r"^(\w)=(\d)$",
        r"$2:$1 $$ $0 $9",
        regex: true,
      ),
      "1:x \$ x=1 \$9\n2:y \$ y=2 \$9",
    );
    expect(replaceFound("a.c", "a.c", r"$1"), r"$1");
  });
}
