import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

void main() {
  final mac = PortablePaths("/a/support", context: p.posix);
  final windows = PortablePaths(r"C:\Users\x\Amped", context: p.windows);

  test("a path inside the support folder travels relative to it", () {
    expect(mac.pack("/a/support/amped/skins/x"), "{support}/amped/skins/x");
    expect(mac.pack("/a/support"), "{support}");
    expect(
      windows.pack(r"C:\Users\x\Amped\amped\skins"),
      "{support}/amped/skins",
    );
  });

  test("it is unpacked into this machine's folder and separators", () {
    expect(
      windows.unpack("{support}/amped/skins/x"),
      r"C:\Users\x\Amped\amped\skins\x",
    );
    expect(mac.unpack("{support}"), "/a/support");
  });

  test("paths outside are left alone", () {
    expect(mac.pack("/a/support-other/x"), "/a/support-other/x");
    expect(mac.pack("/music"), "/music");
    expect(mac.unpack("/music"), "/music");
  });
}
