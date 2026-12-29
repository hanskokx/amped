import "dart:io";
import "dart:typed_data";

import "package:skin_preview/skin_preview.dart";
import "package:test/test.dart";

const _red = [255, 0, 0, 255];
const _blue = [0, 0, 255, 255];

/// A [width] x [height] PNG of one [rgba] color.
List<int> _png(int width, int height, List<int> rgba) {
  List<int> chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    var crc = 0xffffffff;
    for (final byte in body) {
      crc ^= byte;
      for (var bit = 0; bit < 8; bit++) {
        crc = crc & 1 == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
      }
    }
    return [..._be32(data.length), ...body, ..._be32(crc ^ 0xffffffff)];
  }

  final row = [0, for (var x = 0; x < width; x++) ...rgba];
  return [
    137, 80, 78, 71, 13, 10, 26, 10, //
    ...chunk("IHDR", [..._be32(width), ..._be32(height), 8, 6, 0, 0, 0]),
    ...chunk("IDAT", zlib.encode([for (var y = 0; y < height; y++) ...row])),
    ...chunk("IEND", const []),
  ];
}

List<int> _be32(int value) => [
  for (var shift = 24; shift >= 0; shift -= 8) (value >> shift) & 0xff,
];

/// The main window of a modern skin made of [xml] and [images].
SkinPicture _main(String xml, Map<String, List<int>> images) {
  final dir = Directory.systemTemp.createTempSync("modern_skin");
  addTearDown(() => dir.deleteSync(recursive: true));
  File(
    "${dir.path}/skin.xml",
  ).writeAsStringSync(
    '<WinampAbstractionLayer version="1.2">$xml</WinampAbstractionLayer>',
  );
  for (final MapEntry(:key, :value) in images.entries) {
    File("${dir.path}/$key").writeAsBytesSync(value);
  }
  return renderSkinPictureHere(dir.path, "T", 1024, 0, const {})!;
}

/// The red, green, blue and alpha of the pixel at ([x], [y]).
Uint8List _pixel(SkinPicture picture, int x, int y) {
  final at = (y * picture.width + x) * 4;
  return picture.rgba.sublist(at, at + 4);
}

void main() {
  test("a bar its script stretches across the screen is drawn that wide", () {
    final picture = _main(
      """
<elements>
  <bitmap id="handle" file="handle.png"/>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<groupdef id="bar">
  <layer image="red" x="0" y="0"/>
  <layer image="blue" x="-100" relatx="1" y="0"/>
</groupdef>
<container id="main">
  <layout id="normal" background="handle" alphabackground="handle">
    <group id="bar" x="0" y="0" w="600" h="30"/>
  </layout>
</container>""",
      {
        "handle.png": _png(4, 4, const [0, 0, 0, 0]),
        "red.png": _png(100, 30, _red),
        "blue.png": _png(100, 30, _blue),
      },
    );

    // Drawn 900 wide, then enlarged to the 1024 asked for.
    expect((picture.width, picture.height), (1024, 34));
    expect(_pixel(picture, 10, 10), _red);
    expect(_pixel(picture, 1014, 10), _blue);
  });

  test("a window that states only its smallest size is drawn that big", () {
    final picture = _main(
      """
<elements><bitmap id="red" file="red.png"/></elements>
<container id="main">
  <layout id="normal" minimum_w="1024" minimum_h="30">
    <layer image="red" x="0" y="0"/>
  </layout>
</container>""",
      {"red.png": _png(1024, 30, _red)},
    );

    expect((picture.width, picture.height), (1024, 30));
    expect(_pixel(picture, 10, 10), _red);
  });

  test("a window is never smaller than its smallest size", () {
    final picture = _main(
      """
<elements>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<container id="main">
  <layout id="normal" background="red" minimum_w="1024" minimum_h="30">
    <layer image="blue" x="-10" relatx="1" y="0"/>
  </layout>
</container>""",
      {"red.png": _png(512, 30, _red), "blue.png": _png(10, 30, _blue)},
    );

    expect((picture.width, picture.height), (1024, 30));
    expect(_pixel(picture, 1019, 10), _blue);
  });

  test("a window that states no size is as big as its layers", () {
    final picture = _main(
      """
<elements><bitmap id="red" file="red.png"/></elements>
<container id="main">
  <layout id="normal"><layer image="red" x="0" y="0"/></layout>
</container>""",
      {"red.png": _png(1024, 30, _red)},
    );

    expect((picture.width, picture.height), (1024, 30));
    expect(_pixel(picture, 10, 10), _red);
  });

  test("a standard frame the skin does not name draws its groups", () {
    final picture = _main(
      """
<elements>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<groupdef id="wasabi.standardframe.nostatusbar">
  <layer image="red" x="0" y="0"/>
</groupdef>
<groupdef id="face"><layer image="blue" x="0" y="0"/></groupdef>
<container id="main">
  <layout id="normal" w="1024" h="60">
    <Wasabi:StandardFrame:NoStatus x="0" y="0" w="1024" h="60" content="face"/>
  </layout>
</container>""",
      {"red.png": _png(1024, 60, _red), "blue.png": _png(10, 10, _blue)},
    );

    expect(_pixel(picture, 500, 5), _red);
    // The content sits inside the frame, where its default script puts it.
    expect(_pixel(picture, 7, 17), _blue);
  });

  test("a grid draws its ends and stretches its middle", () {
    final picture = _main(
      """
<elements>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<container id="main">
  <layout id="normal" w="1024" h="30">
    <grid left="red" middle="blue" right="red" x="0" y="0" w="0" relatw="1" h="30"/>
  </layout>
</container>""",
      {"red.png": _png(10, 30, _red), "blue.png": _png(10, 30, _blue)},
    );

    expect((picture.width, picture.height), (1024, 30));
    expect(_pixel(picture, 5, 10), _red);
    expect(_pixel(picture, 500, 10), _blue);
    expect(_pixel(picture, 1019, 10), _red);
  });

  test("a group defined again for a later layout leaves the window alone", () {
    final picture = _main(
      """
<elements>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<groupdef id="face"><layer image="red" x="0" y="0"/></groupdef>
<container id="main">
  <layout id="normal" w="1024" h="30"><group id="face" x="0" y="0" w="1024" h="30"/></layout>
  <groupdef id="face"><layer image="blue" x="0" y="0"/></groupdef>
  <layout id="shade" w="1024" h="30"><group id="face" x="0" y="0" w="1024" h="30"/></layout>
</container>""",
      {"red.png": _png(1024, 30, _red), "blue.png": _png(1024, 30, _blue)},
    );

    expect(_pixel(picture, 10, 10), _red);
  });

  test("a grid keeps its top and bottom rows off its middle", () {
    final picture = _main(
      """
<elements>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<container id="main">
  <layout id="normal" w="1024" h="30">
    <grid top="red" middle="blue" bottom="red" fitparent="1"/>
  </layout>
</container>""",
      {"red.png": _png(10, 5, _red), "blue.png": _png(10, 5, _blue)},
    );

    expect(_pixel(picture, 500, 2), _red);
    expect(_pixel(picture, 500, 15), _blue);
    expect(_pixel(picture, 500, 27), _red);
  });

  test("a group defined again outside the container replaces the first", () {
    final picture = _main(
      """
<elements>
  <bitmap id="red" file="red.png"/>
  <bitmap id="blue" file="blue.png"/>
</elements>
<groupdef id="face"><layer image="red" x="0" y="0"/></groupdef>
<container id="main">
  <layout id="normal" w="1024" h="30"><group id="face" x="0" y="0" w="1024" h="30"/></layout>
</container>
<groupdef id="face"><layer image="blue" x="0" y="0"/></groupdef>""",
      {"red.png": _png(1024, 30, _red), "blue.png": _png(1024, 30, _blue)},
    );

    expect(_pixel(picture, 10, 10), _blue);
  });
}
