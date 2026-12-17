import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_widget_methods.dart";

List<String> found(String source) {
  final widgets = widgetClasses([
    blankedOut("class Mine extends StatelessWidget {}"),
  ]);
  return [for (final f in check("a.dart", source, widgets)) f.text];
}

void main() {
  group("catches a widget returned from", () {
    test(
      "a method",
      () => expect(
        found("class A {\n  Widget _row() {\n    return x;\n  }\n}"),
        ["Widget _row() {"],
      ),
    );
    test(
      "an arrow method",
      () => expect(found("  Widget _row() => Text('a');"), hasLength(1)),
    );
    test(
      "a nullable one",
      () => expect(found("  Widget? _row() => null;"), hasLength(1)),
    );
    test(
      "a static one",
      () => expect(found("  static Widget _row() => x;"), hasLength(1)),
    );
    test(
      "a generic one",
      () => expect(
        found("  Widget dropdown<T>({required T v}) => x;"),
        hasLength(1),
      ),
    );
    test(
      "a function of a library",
      () =>
          expect(found("Widget presetsDialog(Shell s) => X();"), hasLength(1)),
    );
    test(
      "a local function",
      () => expect(found("    Widget icon() => Icon(x);"), hasLength(1)),
    );
    test(
      "a list of widgets",
      () => expect(
        found("  List<Widget> _fields(BuildContext c) {"),
        hasLength(1),
      ),
    );
    test(
      "a getter",
      () => expect(found("  Widget get _panel => x;"), hasLength(1)),
    );
    test(
      "a class of the repository",
      () => expect(found("  Mine _mine() => Mine();"), hasLength(1)),
    );
    test(
      "a Flutter widget",
      () => expect(found("  Padding _pad() => x;"), hasLength(1)),
    );
    test(
      "a signature over several lines",
      () => expect(found("  Widget _tile(\n    int a,\n  ) {"), hasLength(1)),
    );
  });

  group("leaves alone", () {
    test(
      "build",
      () => expect(found("  Widget build(BuildContext c) => x;"), isEmpty),
    );
    test(
      "an override",
      () => expect(
        found("  @override\n  Widget buildLeading(BuildContext c) => x;"),
        isEmpty,
      ),
    );
    test(
      "a builder returned",
      () => expect(found("  Widget Function(String)? _b() => null;"), isEmpty),
    );
    test(
      "a builder parameter",
      () => expect(found("  Widget Function(Color) leading,"), isEmpty),
    );
    test(
      "a lookup",
      () => expect(
        found(
          "  static Mine? maybeOf(BuildContext c) => x;\n  static Mine of(BuildContext c) => x;",
        ),
        isEmpty,
      ),
    );
    test("a field", () => expect(found("  final Widget child;"), isEmpty));
    test(
      "a comment",
      () => expect(
        found("  // Widget _row() => x;\n  /// Widget _row() => x;"),
        isEmpty,
      ),
    );
    test(
      "a string",
      () => expect(
        found("  final a = '''\n  Widget _row() => x;\n  ''';"),
        isEmpty,
      ),
    );
    test(
      "a method of another type",
      () => expect(found("  String _row() => 'a';"), isEmpty),
    );
    test(
      "an allowed one",
      () => expect(
        found(
          "  // widget-method: allowed (the framework asks)\n  Widget _row() => x;",
        ),
        isEmpty,
      ),
    );
    test(
      "an allowance without a reason",
      () => expect(
        found("  // widget-method: allowed\n  Widget _row() => x;"),
        hasLength(1),
      ),
    );
  });

  test("finds the repository's widget classes through their parents", () {
    expect(
      widgetClasses([
        "class A extends B {}",
        "class B extends StatelessWidget {}",
      ]),
      containsAll(["A", "B"]),
    );
  });

  test("leaves out a name that another class has as something else", () {
    final widgets = widgetClasses([
      "class Window extends StatelessWidget {}",
      "class Window {}",
      "class Other extends StatelessWidget {}",
    ]);
    expect(widgets, isNot(contains("Window")));
    expect(widgets, contains("Other"));
  });
}
