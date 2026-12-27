import "package:amped_studio_web/share_address.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a link goes through the page that draws its preview", () {
    expect(shareAddress("https://x", "p=abc"), "https://x/s?p=abc");
  });

  test("a link too long for a server keeps its preset in the fragment", () {
    final longest = "p=${"a" * (8000 - "https://x/s?p=".length)}";
    expect(shareAddress("https://x", longest), "https://x/s?$longest");
    expect(
      shareAddress("https://x", "${longest}a"),
      "https://x/studio#${longest}a",
    );
  });

  test("the preset is read from the query, then the fragment", () {
    expect(linkIn("?p=abc&utm=1", ""), "p=abc");
    expect(linkIn("?p=abc", "#p=other"), "p=abc");
    expect(linkIn("", "#p=abc"), "p=abc");
    expect(linkIn("?utm=1", ""), isNull);
    expect(linkIn("", ""), isNull);
    expect(linkIn("", "#section"), "section");
    expect(linkIn("?q=%FF", "#p=abc"), "p=abc");
  });

  test("once read, the preset leaves the query and the rest stays", () {
    expect(withoutLink("?p=abc"), "");
    expect(withoutLink("?p=abc&utm=1"), "?utm=1");
    expect(withoutLink("?utm=1&p=abc"), "?utm=1");
    expect(withoutLink(""), "");
  });
}
