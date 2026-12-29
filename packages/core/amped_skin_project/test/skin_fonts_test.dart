import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

SkinFiles _files(String skin) => SkinFiles({"skin.xml": skin.codeUnits});

void main() {
  test("tells a font from other bytes", () {
    expect(isSkinFontData([0, 1, 0, 0, 0]), isTrue);
    expect(isSkinFontData("OTTOxx".codeUnits), isTrue);
    expect(isSkinFontData("true!".codeUnits), isTrue);
    expect(isSkinFontData("ttcf!".codeUnits), isTrue);
    expect(isSkinFontData("PK..".codeUnits), isFalse);
    expect(isSkinFontData(const []), isFalse);
  });

  test("declares a font in the elements of skin.xml", () {
    final text = skinXmlWithFont(
      _files("<WasabiXML>\n  <elements>\n  </elements>\n</WasabiXML>\n"),
      "fonts/Pixel.ttf",
    );
    expect(
      text,
      contains('<truetypefont id="Pixel" file="fonts/Pixel.ttf"/>'),
    );
  });

  test("gives a second font of one name an id of its own", () {
    final text = skinXmlWithFont(
      _files(
        '<WasabiXML><elements><bitmapfont id="pixel" file="a.png"/> '
        "</elements></WasabiXML>",
      ),
      "fonts/Pixel.ttf",
    );
    expect(text, contains('id="Pixel2" file="fonts/Pixel.ttf"'));
  });

  test("leaves a font that is declared alone", () {
    expect(
      skinXmlWithFont(
        _files('<WasabiXML><truetypefont id="a" file="A.ttf"/></WasabiXML>'),
        "a.ttf",
      ),
      isNull,
    );
  });
}
