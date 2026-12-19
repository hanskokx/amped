import "dart:ui";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

double _ratio(Color a, Color b) {
  final hi = a.computeLuminance() > b.computeLuminance() ? a : b;
  final lo = identical(hi, a) ? b : a;
  return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
}

void main() {
  test("legible colours are left alone", () {
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    expect(wasabiLegible(white, black), white);
  });

  test("grey on a slightly darker grey is lightened until it reads", () {
    // GlassAMP's list: 100,100,100 on 42,42,42.
    const text = Color.fromARGB(255, 100, 100, 100);
    const background = Color.fromARGB(255, 42, 42, 42);
    final fixed = wasabiLegible(text, background);
    expect(_ratio(text, background), lessThan(4.5));
    expect(_ratio(fixed, background), greaterThanOrEqualTo(4.5));
    // As little as it takes, still grey.
    expect(fixed.r, closeTo(fixed.b, 0.001));
    expect(fixed.r, lessThan(0.85));
  });

  test("dark text on a dark background is darkened on a light one", () {
    const text = Color.fromARGB(255, 150, 150, 150);
    const background = Color.fromARGB(255, 230, 230, 230);
    final fixed = wasabiLegible(text, background);
    expect(_ratio(fixed, background), greaterThanOrEqualTo(4.5));
    expect(fixed.r, lessThan(text.r));
  });

  group("wasabiLegibleSurface", () {
    test("a surface the text reads on is left alone", () {
      const white = Color(0xFFFFFFFF);
      const black = Color(0xFF000000);
      expect(wasabiLegibleSurface(white, black), black);
    });

    test("a pale highlight text darkens its surface until it reads", () {
      // Amped Modern's selection: 214,228,255 on 103,136,201, 2.7:1.
      const text = Color.fromARGB(255, 214, 228, 255);
      const background = Color.fromARGB(255, 103, 136, 201);
      final fixed = wasabiLegibleSurface(text, background);
      expect(_ratio(text, background), lessThan(4.5));
      expect(_ratio(text, fixed), greaterThanOrEqualTo(4.5));
      // The surface gives way toward black, as little as it takes.
      expect(fixed.computeLuminance(), lessThan(background.computeLuminance()));
      expect(fixed.r, lessThan(background.r));
    });

    test("a dark highlight text lightens its surface until it reads", () {
      const text = Color.fromARGB(255, 20, 20, 20);
      const background = Color.fromARGB(255, 60, 60, 60);
      final fixed = wasabiLegibleSurface(text, background);
      expect(_ratio(text, background), lessThan(4.5));
      expect(_ratio(text, fixed), greaterThanOrEqualTo(4.5));
      expect(
        fixed.computeLuminance(),
        greaterThan(background.computeLuminance()),
      );
    });

    test("a translucent surface the text reads on is left alone", () {
      const text = Color.fromARGB(255, 214, 228, 255);
      const background = Color.fromARGB(128, 103, 136, 201);
      // Over black, where a translucent colour is measured, the selection
      // darkens and the pale text reads on it.
      expect(wasabiLegibleSurface(text, background), background);
    });

    test("a translucent surface that does not read darkens, alpha kept", () {
      const white = Color(0xFFFFFFFF);
      const background = Color.fromARGB(200, 230, 230, 230);
      final fixed = wasabiLegibleSurface(white, background);
      expect(fixed.a, background.a);
      expect(fixed.computeLuminance(), lessThan(background.computeLuminance()));
    });
  });
}
