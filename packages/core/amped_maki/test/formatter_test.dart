import "package:amped_maki/amped_maki.dart";
import "package:amped_maki/src/wasabi_headers.g.dart";
import "package:test/test.dart";

List<String> _tokens(String source) => [
  for (final t in tokenizeMaki(source))
    if (t.kind != MakiTokenKind.comment) t.text(source),
];

void main() {
  test("indents by braces and sets spacing", () {
    const messy = """
#include <lib/std.mi>
Global Timer t;
System.onScriptLoaded(){
t=new Timer;
if(t!=null&&x>=3){
t.setDelay( 5 ,6 );
}else{
  y = -1+ - x;
}
for(Int i=0;i<3;i++){ count ++ ; }
}
""";
    expect(formatMaki(messy), """
#include <lib/std.mi>
Global Timer t;
System.onScriptLoaded() {
  t = new Timer;
  if (t != null && x >= 3) {
    t.setDelay(5, 6);
  } else {
    y = -1 + -x;
  }
  for (Int i = 0; i < 3; i++) { count++; }
}
""");
  });

  test("blank lines collapse, trailing space goes, one final newline", () {
    expect(
      formatMaki("\n\nInt a;   \n\n\n\nInt b;\n\n\n"),
      "Int a;\n\nInt b;\n",
    );
    expect(formatMaki(""), "");
    expect(formatMaki("   \n"), "");
  });

  test("line ends become \\n", () {
    expect(formatMaki("Int a;\r\nInt b;\r\n"), "Int a;\nInt b;\n");
  });

  test("a continued call is indented under its line", () {
    expect(
      formatMaki("f(a,\nb,\n    c);\nInt x;\n"),
      "f(a,\n  b,\n  c);\nInt x;\n",
    );
    expect(formatMaki("f(\na\n);\n"), "f(\n  a\n);\n");
  });

  test("comments and strings are left as they are", () {
    const source = """
// a   comment
x = "a   //  b" ;   // trailing
/* block
     keeps   its lines
*/
y = 1; /* one */ z = 2;
""";
    final formatted = formatMaki(source);
    expect(formatted, contains('"a   //  b"'));
    expect(formatted, contains("// a   comment"));
    expect(formatted, contains("/* block\n     keeps   its lines\n*/"));
    expect(formatted, contains("y = 1; /* one */ z = 2;"));
    expect(formatted, contains('x = "a   //  b"; // trailing'));
  });

  test("a preprocessor line keeps its text and its comment is apart", () {
    expect(
      formatMaki("  #define  X   5 // five\n  #include   <a.mi>\n"),
      "#define  X   5 // five\n#include   <a.mi>\n",
    );
  });

  test("a brace inside a comment or string does not change the indent", () {
    expect(
      formatMaki('f() {\n// }\ng("}");\n}\nInt a;\n'),
      'f() {\n  // }\n  g("}");\n}\nInt a;\n',
    );
  });

  test("formatting is idempotent", () {
    const source = """
Global Int   a,b ;
Int f(Int x){return x*2-(-x);}
A.onB(){ if(a){b=1;}else if (c)
 { d(); } }
""";
    final once = formatMaki(source);
    expect(formatMaki(once), once);
  });

  test("tokens, their order and lines stay the same", () {
    const source = """
Global Int   a,b ;
Int f(Int x){return x*2-(-x)+a[1]-- - ++b;}
A.onB(){ if(!a&&~b){b=1;}else if (c)
 { d(); } }
""";
    final formatted = formatMaki(source);
    expect(_tokens(formatted), _tokens(source));
    expect(
      formatted.split("\n").length,
      source.split("\n").length,
      reason: "no line is added or removed",
    );
  });

  test("a formatted script compiles to the same binary", () {
    // The header files the compiler carries are real scripts; the same
    // script is compiled with its headers as they are and formatted.
    const script = """
#include <lib/std.mi>
Global Timer t;
Global Int n;
Int twice(Int a) { return a*2; }
System.onScriptLoaded(){
t=new Timer;
t.setDelay( twice(3) );
n = n+1 - -2;
if(n>3&&n<9){ t.start(); }
}
t.onTimer(){ n++; }
""";
    final plain = MakiMemorySources({"a.m": script});
    final tidy = MakiMemorySources({"a.m": formatMaki(script)});
    final a = analyzeMaki(plain, "a.m");
    final b = analyzeMaki(tidy, "a.m");
    expect(a.ok, isTrue, reason: "${a.diagnostics}");
    expect(b.binary, a.binary);
  });

  test("the language's own headers keep their tokens and format steadily", () {
    expect(wasabiHeaders, isNotEmpty);
    for (final MapEntry(:key, :value) in wasabiHeaders.entries) {
      final once = formatMaki(value);
      expect(_tokens(once), _tokens(value), reason: key);
      expect(formatMaki(once), once, reason: key);
    }
  });
}
