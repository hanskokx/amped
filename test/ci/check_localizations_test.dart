import "package:analyzer/dart/analysis/utilities.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_localizations.dart";

/// The string literal of `var x = <source>;`, for the fixtures below.
StringLiteral literalOf(String source) {
  final unit = parseString(content: "var x = $source;").unit;
  final declaration = unit.declarations.single as TopLevelVariableDeclaration;
  return declaration.variables.variables.single.initializer! as StringLiteral;
}

void main() {
  group("ARB parsing", () {
    test("keeps the message keys and drops the metadata", () {
      expect(
        arbKeys(
          '{"hello": "Hello", "@hello": {"description": "d"}, '
          '"@@locale": "en"}',
        ),
        {"hello"},
      );
    });
  });

  group("l10n.yaml parsing", () {
    test(
      "reads the flat pairs, dropping comments and quotes",
      () => expect(
        parseL10nYaml(
          "# a comment\n"
          "arb-dir: lib/l10n\n"
          'template-arb-file: "app_en.arb"\n'
          "output-class: AppLocalizations\n"
          "\n",
        ),
        {
          "arb-dir": "lib/l10n",
          "template-arb-file": "app_en.arb",
          "output-class": "AppLocalizations",
        },
      ),
    );
  });

  test("derives a class name from an output file name", () {
    expect(
      classNameFromOutputFile("app_localizations.dart"),
      "AppLocalizations",
    );
    expect(
      classNameFromOutputFile("file_info_localizations.dart"),
      "FileInfoLocalizations",
    );
  });

  group("literal content", () {
    void expectContent(String source, String content) {
      expect(literalContent(literalOf(source)), content);
    }

    test("a plain string", () => expectContent('"Hello"', "Hello"));
    test(
      "the literal parts of an interpolation",
      () => expectContent(r'"Version $v"', "Version "),
    );
    test(
      "adjacent strings",
      () => expectContent('"foo " "bar"', "foo bar"),
    );

    group("holds text to translate", () {
      bool translatable(String source) =>
          hasTranslatableText(literalOf(source));

      test("a word", () => expect(translatable('"Hello"'), isTrue));
      test(
        "a word around a hole",
        () => expect(translatable(r'"Version $v"'), isTrue),
      );
      test(
        "a letter behind an escape",
        () => expect(translatable(r'"\u00e9t\u00e9"'), isTrue),
      );
      test(
        "percent after a hole",
        () => expect(translatable(r'"$percent%"'), isFalse),
      );
      test(
        "a hole between punctuation",
        () => expect(translatable(r'"$a. ${b}"'), isFalse),
      );
      test(
        "a glyph",
        () => expect(translatable(r'"\u25BE"'), isFalse),
      );
      test(
        "only a hole",
        () => expect(translatable(r'"${_rgb[i]}"'), isFalse),
      );
      test(
        "a digit",
        () => expect(translatable('"404"'), isFalse),
      );
    });
  });

  group("unused keys", () {
    test(
      "a key is read when the receiver is that catalog's class",
      () => expect(
        unusedKeys(
          {
            "AppLocalizations": {"close", "save"},
            "SkinsLocalizations": {"close"},
          },
          {
            ("AppLocalizations", "close"),
          },
        ),
        {
          ("AppLocalizations", "save"),
          ("SkinsLocalizations", "close"),
        },
      ),
    );

    test("a read of another class keeps nothing", () {
      expect(
        unusedKeys(
          {
            "AppLocalizations": {"close"},
          },
          {
            ("SomeOtherClass", "close"),
          },
        ),
        {
          ("AppLocalizations", "close"),
        },
      );
    });
  });

  test("every allowed string carries a reason", () {
    for (final entry in allowedStrings.entries) {
      expect(entry.value, isNotEmpty, reason: entry.key);
    }
  });
}
