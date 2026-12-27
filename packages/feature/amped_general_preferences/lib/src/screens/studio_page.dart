import "dart:async";
import "dart:convert";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_theme/amped_theme.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

import "../generated/general_preferences_localizations.dart";

/// The Studio page of the Preferences dialog.
const PreferencesPage studioPage = PreferencesPage("studio");

/// The Studio page's groups: the studios' brightness, and the code editor's
/// theme for each. [open] shows a theme's page.
List<PreferenceGroup> studioPreferences({
  required StudioSettings settings,
  required AppLocalizations localizations,
  ValueChanged<Uri>? open,
  ThemePicker? pick,
}) {
  final l10n = _lookup(localizations);
  PreferenceSelect<String> themes(Brightness brightness) {
    final found = settings.themes(brightness);
    return PreferenceSelect<String>(
      id: "${brightness.name}Theme",
      label: brightness == Brightness.light
          ? l10n.studioLightTheme
          : l10n.studioDarkTheme,
      value: settings.themeId(brightness),
      values: [EditorTheme.amped, for (final theme in found) theme.id],
      labelOf: (id) =>
          found.where((theme) => theme.id == id).firstOrNull?.name ??
          l10n.studioAmpedTheme,
      onChanged: (id) => unawaited(settings.setTheme(brightness, id)),
    );
  }

  return [
    PreferenceGroup(
      id: "studioAppearance",
      title: l10n.appearanceGroup,
      icon: Icons.brightness_6_outlined,
      items: [
        PreferenceThemeModes(
          id: "studioBrightness",
          label: l10n.studioBrightness,
          drawing: ThemeModeDrawing.code,
          value: settings.brightness,
          labelOf: (mode) => switch (mode) {
            ThemeMode.system => l10n.studioMatchAmped,
            ThemeMode.light => l10n.themeLight,
            ThemeMode.dark => l10n.themeDark,
          },
          onChanged: (mode) => unawaited(settings.setBrightness(mode)),
        ),
      ],
    ),
    PreferenceGroup(
      id: "studioEditor",
      title: l10n.studioEditorThemes,
      icon: Icons.code,
      items: [
        for (final brightness in Brightness.values.reversed) ...[
          themes(brightness),
          PreferenceCustom(
            id: "${brightness.name}ThemePreview",
            label: l10n.studioThemePreview,
            builder: (context) => _ThemePreview(
              brightness: brightness,
              theme: settings.themeFor(brightness),
              label: l10n.studioThemePreview,
              creditOf: (theme) =>
                  l10n.studioThemeCredit(theme.name, theme.credit!),
              open: open ?? _launch,
            ),
          ),
        ],
        PreferenceAction(
          id: "studioImport",
          label: l10n.studioImportTheme,
          subtitle: switch (settings.importProblem) {
            null => l10n.studioImportHint,
            ThemeImportProblem.unreadable => l10n.studioImportUnreadable,
            ThemeImportProblem.noColors => l10n.studioImportNoColors,
            ThemeImportProblem.include => l10n.studioImportInclude,
          },
          icon: Icons.file_open_outlined,
          onPressed: () => unawaited(_import(settings, pick ?? _pickFile)),
        ),
        for (final theme in settings.imported)
          PreferenceAction(
            id: "remove-${theme.id}",
            label: l10n.studioRemoveTheme(theme.name),
            icon: Icons.delete_outline,
            onPressed: () => unawaited(settings.removeTheme(theme.id)),
          ),
      ],
    ),
  ];
}

/// Asks for a theme's file: its name and its text, or null when none was
/// picked.
typedef ThemePicker = Future<({String name, String text})?> Function();

Future<({String name, String text})?> _pickFile() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(label: "JSON", extensions: ["json", "jsonc"]),
    ],
  );
  if (file == null) return null;
  // Bytes that are no text are no theme, which the reading says.
  final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
  return (name: file.name.split(".").first, text: text);
}

Future<void> _import(StudioSettings settings, ThemePicker pick) async {
  final picked = await pick();
  if (picked == null) return;
  await settings.importTheme(picked.text, fallbackName: picked.name);
}

/// A few lines of script as [theme] colors them; Amped's own when null.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({
    required this.brightness,
    required this.theme,
    required this.label,
    required this.creditOf,
    required this.open,
  });

  final Brightness brightness;
  final EditorTheme? theme;
  final String label;
  final String Function(EditorTheme theme) creditOf;
  final ValueChanged<Uri> open;

  static const String _sample =
      "// Scrolls the song title.\n"
      "Function scroll(int step);\n"
      'Global String title = "Amped";\n'
      "scroll(step) { if (step > 0) offset = step * 2; }";

  @override
  Widget build(BuildContext context) {
    final own = ampedThemeData(
      brightness: brightness,
      tint: context.amped.accent,
    ).extension<AmpedPalette>()!;
    final palette = theme?.apply(own) ?? own;
    final spans = <TextSpan>[];
    var done = 0;
    for (final span in CodeLanguage.maki.highlight(_sample)) {
      spans
        ..add(TextSpan(text: _sample.substring(done, span.start)))
        ..add(
          TextSpan(
            text: _sample.substring(span.start, span.end),
            style: palette.syntaxStyle(span.kind),
          ),
        );
      done = span.end;
    }
    spans.add(TextSpan(text: _sample.substring(done)));
    final chosen = theme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: label,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ColoredBox(
                key: ValueKey(("themePreview", brightness)),
                color: palette.code,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  // Long lines scroll rather than wrap, as in the editor.
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ExcludeSemantics(
                      child: Text.rich(
                        TextSpan(
                          style: AmpedText.code(size: 12, color: palette.text),
                          children: spans,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Someone else's theme says whose, right under it.
          if (chosen != null && chosen.credit != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PlatformTextButton(
                onPressed: () => open(Uri.parse(chosen.link!)),
                // As quiet as the card's own lines, under the preview.
                style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(color: context.amped.line),
                  backgroundColor: Colors.transparent,
                  foregroundColor: context.amped.muted,
                  textStyle: Theme.of(context).textTheme.bodySmall,
                  minimumSize: const Size.fromHeight(28),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.standard,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 6,
                  children: [
                    Flexible(child: Text(creditOf(chosen))),
                    const PlatformGlyph(Icons.open_in_new, size: 12),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void _launch(Uri uri) =>
    unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));

GeneralPreferencesLocalizations _lookup(AppLocalizations localizations) =>
    lookupGeneralPreferencesLocalizations(
      Locale(localizations.localeName.split("_").first),
    );

/// The Studio page as the Preferences dialog lists it.
PreferencesPageSpec studioPageSpec({
  required StudioSettings settings,
  ValueChanged<Uri>? open,
  ThemePicker? pick,
}) => PreferencesPageSpec(
  page: studioPage,
  title: (localizations) => _lookup(localizations).studioPreferencesTitle,
  icon: Icons.code,
  builder: (context, {required active}) {
    final localizations = AppLocalizations.of(context);
    final l10n = _lookup(localizations);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.code,
        title: l10n.studioPreferencesTitle,
        hint: l10n.studioPreferencesHint,
        groups: studioPreferences(
          settings: settings,
          localizations: localizations,
          open: open,
          pick: pick,
        ),
      ),
    );
  },
);
