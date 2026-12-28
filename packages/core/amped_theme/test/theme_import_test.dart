import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const _theme = """
// A theme with comments and trailing commas.
{
  "name": "Night",
  "type": "dark",
  "colors": {
    "editor.background": "#101020",
    "editor.foreground": "#EEE",
    "editor.selectionBackground": "#33333380", /* see "through" */
  },
  "tokenColors": [
    {"scope": "comment, string.url", "settings": {"foreground": "#111111",
      "fontStyle": "italic"}},
    {"scope": ["keyword"], "settings": {"foreground": "#222222",
      "fontStyle": "bold"}},
    {"scope": ["keyword.operator"], "settings": {"foreground": "#333333"}},
    {"scope": "source.cpp variable", "settings": {"foreground": "#999999"}},
    {"scope": "variable", "settings": {"foreground": "#444444"}},
  ],
}
""";

void main() {
  test("a VS Code theme gives its colors to each kind by scope", () {
    final theme = parseEditorTheme(_theme, id: "i", fallbackName: "file");
    expect(theme.name, "Night");
    expect(theme.brightness, Brightness.dark);
    expect(theme.background, const Color(0xFF101020));
    expect(theme.text, const Color(0xFFEEEEEE));
    expect(theme.selection, const Color(0x80333333));
    expect(theme.syntax["comment"], const Color(0xFF111111));
    expect(theme.syntax["docComment"], const Color(0xFF111111));
    expect(theme.syntax["control"], const Color(0xFF222222));
    expect(theme.syntax["operator"], const Color(0xFF333333));
    expect(theme.syntax["variable"], const Color(0xFF444444));
    expect(theme.syntax["parameter"], const Color(0xFF444444));
    expect(theme.syntax, isNot(contains("number")));
    expect(theme.italic, contains("comment"));
    expect(theme.bold, contains("control"));
  });

  test("a file that is no theme says why", () {
    ThemeImportProblem? problem(String text) {
      try {
        parseEditorTheme(text, id: "i", fallbackName: "file");
        return null;
      } on ThemeImportException catch (error) {
        return error.problem;
      }
    }

    expect(problem("PK nonsense"), ThemeImportProblem.unreadable);
    expect(problem('{"name": "x"}'), ThemeImportProblem.noColors);
    expect(problem('{"include": "./a.json"}'), ThemeImportProblem.include);
  });

  test("an imported theme is kept, offered and removed", () async {
    final store = MemoryKeyValueStore();
    final settings = StudioSettings(store);
    await settings.importTheme(_theme, fallbackName: "night");
    expect(settings.importProblem, isNull);
    final again = StudioSettings(store);
    final theme = again.imported.single;
    expect(theme.name, "Night");
    expect(again.themeId(Brightness.dark), theme.id);
    await again.removeTheme(theme.id);
    expect(again.imported, isEmpty);
    expect(again.themeFor(Brightness.dark), isNull);
    await again.importTheme("nonsense", fallbackName: "x");
    expect(again.importProblem, ThemeImportProblem.unreadable);
  });
}
