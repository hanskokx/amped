import "dart:typed_data";

/// The colors of the starter skin, as `0xRRGGBB`.
abstract final class StarterColors {
  static const int frame = 0x2B303B;
  static const int face = 0x3A4150;
  static const int light = 0x586275;
  static const int shadow = 0x14171D;
  static const int display = 0x0F1216;
  static const int accent = 0x4FD1C5;
  static const int ink = 0xE6EAF0;
  static const int dim = 0x6B7385;
  static const int gutter = 0xFF00FF;
}

/// A picture being painted, with the few shapes the starter skin is made of.
/// Everything is clipped to the picture.
class StarterBitmap {
  StarterBitmap(this.width, this.height, [int color = StarterColors.frame])
    : _pixels = Uint32List(width * height)..fillRange(0, width * height, color);

  final int width;
  final int height;
  final Uint32List _pixels;

  void fill(int x, int y, int w, int h, int color) {
    for (var row = y; row < y + h; row++) {
      if (row < 0 || row >= height) continue;
      for (var column = x; column < x + w; column++) {
        if (column >= 0 && column < width) {
          _pixels[row * width + column] = color;
        }
      }
    }
  }

  /// A raised plate, or a sunken one when [sunken].
  void plate(
    int x,
    int y,
    int w,
    int h, {
    bool sunken = false,
    int color = StarterColors.face,
  }) {
    final top = sunken ? StarterColors.shadow : StarterColors.light;
    final bottom = sunken ? StarterColors.light : StarterColors.shadow;
    fill(x, y, w, h, color);
    fill(x, y, w, 1, top);
    fill(x, y, 1, h, top);
    fill(x, y + h - 1, w, 1, bottom);
    fill(x + w - 1, y, 1, h, bottom);
  }

  /// A push button, its mark moved by one pixel while [pressed].
  void button(
    int x,
    int y,
    int w,
    int h, {
    required bool pressed,
    String label = "",
    int color = StarterColors.ink,
  }) {
    plate(x, y, w, h, sunken: pressed);
    final shift = pressed ? 1 : 0;
    center(x + shift, y + shift, w, h, label, color);
  }

  /// [text] in the middle of the rectangle.
  void center(int x, int y, int w, int h, String text, int color) => write(
    x + (w - textWidth(text)) ~/ 2,
    y + (h - 5) ~/ 2,
    text,
    color,
  );

  static int textWidth(String text) => text.isEmpty ? 0 : text.length * 4 - 1;

  /// [text] in the starter's own 3x5 letters, its top left at ([x], [y]).
  void write(int x, int y, String text, int color) {
    for (var i = 0; i < text.length; i++) {
      glyph(x + i * 4, y, text[i], color);
    }
  }

  void glyph(int x, int y, String char, int color) {
    final rows = _font[char.toUpperCase()];
    if (rows == null) return;
    for (var row = 0; row < 5; row++) {
      final bits = int.parse(rows[row], radix: 8);
      for (var column = 0; column < 3; column++) {
        if (bits & (4 >> column) != 0) fill(x + column, y + row, 1, 1, color);
      }
    }
  }

  /// A mark drawn from rows of `#` and `.`, its top left at ([x], [y]).
  void mark(int x, int y, List<String> rows, int color) {
    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        if (rows[row][column] == "#") fill(x + column, y + row, 1, 1, color);
      }
    }
  }

  /// The picture as a 24-bit `.bmp`.
  Uint8List toBmp() {
    final stride = (width * 3 + 3) & ~3;
    final size = 54 + stride * height;
    final bytes = Uint8List(size);
    ByteData.sublistView(bytes)
      ..setUint8(0, 0x42)
      ..setUint8(1, 0x4D)
      ..setUint32(2, size, Endian.little)
      ..setUint32(10, 54, Endian.little)
      ..setUint32(14, 40, Endian.little)
      ..setInt32(18, width, Endian.little)
      ..setInt32(22, height, Endian.little)
      ..setUint16(26, 1, Endian.little)
      ..setUint16(28, 24, Endian.little)
      ..setUint32(34, stride * height, Endian.little);
    for (var y = 0; y < height; y++) {
      // Rows go from the bottom up.
      var at = 54 + (height - 1 - y) * stride;
      for (var x = 0; x < width; x++) {
        final color = _pixels[y * width + x];
        bytes[at++] = color & 0xFF;
        bytes[at++] = (color >> 8) & 0xFF;
        bytes[at++] = (color >> 16) & 0xFF;
      }
    }
    return bytes;
  }

  // Each letter is five rows of three pixels, a row per octal digit.
  static const Map<String, String> _font = {
    "A": "25755",
    "B": "65656",
    "C": "34443",
    "D": "65556",
    "E": "74647",
    "F": "74644",
    "G": "34553",
    "H": "55755",
    "I": "72227",
    "J": "11152",
    "K": "55655",
    "L": "44447",
    "M": "57755",
    "N": "65555",
    "O": "25552",
    "P": "65644",
    "Q": "25563",
    "R": "65655",
    "S": "34216",
    "T": "72222",
    "U": "55557",
    "V": "55552",
    "W": "55775",
    "X": "55255",
    "Y": "55222",
    "Z": "71247",
    "0": "75557",
    "1": "26227",
    "2": "61247",
    "3": "61216",
    "4": "55711",
    "5": "74616",
    "6": "34757",
    "7": "71122",
    "8": "75757",
    "9": "75716",
    ".": "00002",
    ":": "02020",
    "(": "12221",
    ")": "42224",
    "-": "00700",
    "'": "22000",
    "!": "22202",
    "_": "00007",
    "+": "02720",
    r"\": "44211",
    "/": "11244",
    "[": "32223",
    "]": "62226",
    "^": "25000",
    "&": "25253",
    "%": "51245",
    ",": "00024",
    "=": "07070",
    "<": "12421",
    ">": "42124",
    r"$": "36236",
    "#": "57575",
    '"': "55000",
    "@": "25743",
    "?": "61202",
    "*": "05250",
  };
}
