import "package:amped_code_editor/amped_code_editor.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

// A value written with | at the caret, or around the selection.
TextEditingValue value(String marked) {
  final base = marked.indexOf("|");
  final rest = marked.replaceFirst("|", "");
  final extent = rest.indexOf("|");
  return TextEditingValue(
    text: rest.replaceFirst("|", ""),
    selection: TextSelection(
      baseOffset: base,
      extentOffset: extent < 0 ? base : extent,
    ),
  );
}

String marked(TextEditingValue value) {
  final TextSelection(:start, :end, :isCollapsed) = value.selection;
  final text = isCollapsed
      ? value.text
      : value.text.replaceRange(end, end, "|");
  return text.replaceRange(start, start, "|");
}

void main() {
  const marks = CodeComments(open: "/*", close: "*/");

  test("a line comment goes on the selected lines and comes off again", () {
    final on = toggleComment(value("|  a\n\n    b|\nc"));
    expect(marked(on), "|  // a\n\n  //   b|\nc");
    expect(marked(toggleComment(on)), "|  a\n\n    b|\nc");
    expect(toggleComment(value("|  ")).text, "  ");
  });

  test("a language with only a pair of marks puts them around the lines", () {
    final on = toggleComment(value("  a|"), marks);
    expect(on.text, "  /* a */");
    expect(toggleComment(on, marks).text, "  a");
    expect(toggleComment(value("a|"), const CodeComments()).text, "a");
  });

  test("a block comment goes around the selection and comes off again", () {
    final on = toggleBlockComment(value("x |yz| w"), marks);
    expect(marked(on), "x |/* yz */| w");
    expect(marked(toggleBlockComment(on, marks)), "x |yz| w");
    expect(toggleBlockComment(value("a|"), marks).text, "/* a */");
    expect(toggleBlockComment(value("a|"), const CodeComments()).text, "a");
  });

  test("indenting and outdenting", () {
    expect(marked(indent(value("a|b"))), "a  |b");
    expect(marked(indent(value("|a\n\nb|"))), "|  a\n\n  b|");
    expect(marked(indentLines(value("|"))), "  |");
    expect(marked(outdent(value("|  a\n\tb\n c|"))), "|a\nb\nc|");
    expect(marked(outdent(value("  |a"))), "|a");
  });

  test("moving lines up and down, stopping at the ends", () {
    expect(marked(moveLines(value("a|\nb\nc"), down: true)), "b\na|\nc");
    expect(marked(moveLines(value("a\nb\nc|"), down: false)), "a\nc|\nb");
    expect(marked(moveLines(value("a\nb|"), down: false)), "b|\na");
    expect(marked(moveLines(value("a|\nb"), down: false)), "a|\nb");
    expect(marked(moveLines(value("a\nb|"), down: true)), "a\nb|");
  });

  test("duplicating and deleting lines", () {
    expect(marked(duplicateLines(value("a|\nb"))), "a\na|\nb");
    expect(marked(duplicateLines(value("a|\nb"), up: true)), "a|\na\nb");
    expect(marked(deleteLines(value("a|\nb"))), "|b");
    expect(marked(deleteLines(value("a\nb|"))), "a|");
    expect(marked(deleteLines(value("a|"))), "|");
  });

  test("selecting a line, then the next one", () {
    final one = selectLine(value("a|\nb\nc"));
    expect(marked(one), "|a\n|b\nc");
    expect(marked(selectLine(one)), "|a\nb\n|c");
    expect(marked(selectLine(value("a|"))), "|a|");
  });

  test("opening a line below or above keeps the indentation", () {
    expect(marked(insertLine(value("  a|b"))), "  ab\n  |");
    expect(marked(insertLine(value("  a|b"), above: true)), "  |\n  ab");
  });

  test("picking a word, then the next place it says the same", () {
    final word = selectNext(value("fo|o bar foo"));
    expect(marked(word), "|foo| bar foo");
    final next = selectNext(word);
    expect(marked(next), "foo bar |foo|");
    expect(marked(selectNext(next)), "|foo| bar foo");
    expect(marked(selectNext(value("a | b"))), "a | b");
  });

  test("a value without a selection is left alone", () {
    const none = TextEditingValue(text: "a\nb");
    final commands = <TextEditingValue Function(TextEditingValue)>[
      toggleComment,
      (v) => toggleBlockComment(v, marks),
      outdent,
      (v) => moveLines(v, down: true),
      duplicateLines,
      deleteLines,
      selectLine,
      insertLine,
      selectNext,
    ];
    for (final command in commands) {
      expect(command(none), none);
    }
  });
}
