import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";

InsertedDisc _at(String path) =>
    InsertedDisc(mountPath: path, volumeName: "Disc");

void main() {
  group("isAt: the disc the system hands over", () {
    test("a mount folder, with or without a closing slash", () {
      final disc = _at("/Volumes/Kind of Blue");
      expect(disc.isAt("/Volumes/Kind of Blue"), isTrue);
      expect(disc.isAt("/Volumes/Kind of Blue/"), isTrue);
      expect(disc.isAt("/Volumes/Other"), isFalse);
    });

    test("a file address, as a desktop passes it", () {
      final disc = _at("/run/media/me/Kind of Blue");
      expect(disc.isAt("file:///run/media/me/Kind%20of%20Blue"), isTrue);
      expect(disc.isAt("file:///run/media/me/Kind%20of%20Blue/"), isTrue);
    });

    test("the cdda address of an audio CD is its device", () {
      final disc = _at("/dev/sr0");
      expect(disc.isAt("cdda://sr0/"), isTrue);
      expect(disc.isAt("cdda://sr0"), isTrue);
      expect(disc.isAt("cdda://sr1/"), isFalse);
      expect(disc.isAt("cdda:///"), isFalse);
    });

    test("a drive letter is the same in every spelling Windows has", () {
      final disc = _at(r"\\.\E:");
      for (final spelling in [r"E:\", "E:", "e:/", r"\\.\E:"]) {
        expect(disc.isAt(spelling), isTrue, reason: spelling);
      }
      expect(disc.isAt(r"F:\"), isFalse);
    });

    test("nothing matches nothing", () {
      expect(_at("/dev/sr0").isAt(""), isFalse);
      expect(_at("/dev/sr0").isAt("   "), isFalse);
      expect(_at("/").isAt("/"), isTrue);
    });
  });

  test("an inserted disc is the one at its mount path", () {
    expect(_at("/a"), _at("/a"));
    expect(_at("/a").hashCode, _at("/a").hashCode);
    expect(_at("/a"), isNot(_at("/b")));
  });
}
