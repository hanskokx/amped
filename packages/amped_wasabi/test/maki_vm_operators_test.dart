import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";

void main() {
  testWidgets("integer, float, string and object operators", (tester) async {
    final run = await runMaki(
      tester,
      onLoaded: r"""
  Int a = 12;
  Int b = 10;
  note("bit:" + integertostring(a & b) + "," + integertostring(a | b) + "," + integertostring(a ^ b) + "," + integertostring(1 << 4) + "," + integertostring(256 >> 2) + "," + integertostring(~a));
  Float f = 1.5;
  f++; f++; f--;
  note("inc:" + floattostring(f, 1) + " neg:" + floattostring(-f, 1));
  Int z = 0;
  note("div:" + integertostring(5 / z) + integertostring(5 % 3));
  note("mix:" + integertostring(7 / 2) + " " + floattostring(7.0 / 2.0, 1) + " " + floattostring(2.0 * 3, 1));
  String s = "42";
  note("str:" + integertostring(s == "42") + integertostring(s != "41") + integertostring("a" < "b") + integertostring("b" <= "a"));
  note("obj:" + integertostring(lay == lay) + integertostring(lay != null) + integertostring(lay == null) + integertostring(lay != getContainer("main").getLayout("normal")));
  Boolean t = true;
  Boolean u = false;
  note("bool:" + integertostring(t && !u) + integertostring(u || u) + integertostring(t == u));
  Int i = 5;
  while (i > 0) { i = i - 2; }
  note("loop:" + integertostring(i));
  note("float:" + integertostring(1.5 < 2.5) + integertostring(2.5 == 2.5) + integertostring(3.0 >= 4.0));
  Int j = 3;
  j -= 1; j *= 5; j += 2; j /= 4;
  note("assign:" + integertostring(j));
""",
    );
    final log = run.log;
    expect(log, contains("bit:8,14,6,16,64,-13;"));
    expect(log, contains("inc:2.5 neg:-2.5;"));
    expect(log, contains("div:02;"));
    expect(log, contains("mix:3 3.5 6.0;"));
    expect(log, contains("str:1110;"));
    expect(log, contains("obj:1100;"));
    expect(log, contains("bool:100;"));
    expect(log, contains("loop:-1;"));
    expect(log, contains("float:110;"));
    expect(log, contains("assign:3;"));
  });
}
