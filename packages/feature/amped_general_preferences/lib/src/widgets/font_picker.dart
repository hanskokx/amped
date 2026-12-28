import "dart:async";
import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/general_preferences_localizations.dart";

/// A font file picked to be loaded, or null when none was.
typedef FontFilePicker = Future<({String name, Uint8List bytes})?> Function();

/// The editor's font: a drop-down that can be searched, with each family's
/// name set in it, in groups that fold away.
class FontPicker extends StatefulWidget {
  const FontPicker({
    required this.settings,
    required this.l10n,
    required this.pick,
    super.key,
  });

  final StudioSettings settings;
  final GeneralPreferencesLocalizations l10n;
  final FontFilePicker pick;

  @override
  State<FontPicker> createState() => _FontPickerState();
}

/// A line of the list: a heading of a group, or a family to choose.
typedef _Line = ({
  FontKind? group,
  String? family,
  String label,
  String? file,
});

class _FontPickerState extends State<FontPicker> {
  final MenuController _menu = MenuController();
  final TextEditingController _search = TextEditingController();

  /// The groups that are open; monospaced, to begin with.
  final Set<FontKind> _open = {FontKind.monospaced};
  List<FontFace> _installed = const [];

  StudioSettings get _settings => widget.settings;

  @override
  void initState() {
    super.initState();
    unawaited(
      _settings.installedFonts.then((fonts) {
        if (mounted) setState(() => _installed = fonts);
      }),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _choose(String? family) {
    _menu.close();
    unawaited(
      _settings.setFont(_settings.font.copyWith(family: () => family)),
    );
  }

  Future<void> _load() async {
    _menu.close();
    final file = await widget.pick();
    if (file == null) return;
    final family = await _settings.addFontFile(file.name, file.bytes);
    if (family != null) _choose(family);
  }

  List<_Line> get _lines {
    final l10n = widget.l10n;
    final wanted = _search.text.trim().toLowerCase();
    bool matches(String name) => name.toLowerCase().contains(wanted);
    final own = l10n.studioFontOwn;
    return [
      if (matches(own)) (group: null, family: null, label: own, file: null),
      for (final MapEntry(key: file, value: family)
          in _settings.loadedFonts.entries)
        if (matches(family))
          (group: null, family: family, label: family, file: file),
      for (final kind in FontKind.values)
        if (_installed.any((f) => f.kind == kind && matches(f.family))) ...[
          (
            group: kind,
            family: null,
            label: switch (kind) {
              FontKind.monospaced => l10n.studioFontMonospaced,
              FontKind.sansSerif => l10n.studioFontSansSerif,
              FontKind.serif => l10n.studioFontSerif,
              FontKind.script => l10n.studioFontScript,
              FontKind.decorative => l10n.studioFontDecorative,
              FontKind.other => l10n.studioFontOther,
            },
            file: null,
          ),
          // A search looks into the closed groups too.
          if (wanted.isNotEmpty || _open.contains(kind))
            for (final font in _installed)
              if (font.kind == kind && matches(font.family))
                (
                  group: null,
                  family: font.family,
                  label: font.family,
                  file: null,
                ),
        ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final chosen = _settings.font.family;
    final lines = _lines;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        spacing: 8,
        children: [
          Expanded(child: Text(l10n.studioFont)),
          PlatformMenuAnchor(
            controller: _menu,
            menuChildren: [
              SizedBox(
                width: 320,
                height: 400,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: PlatformTextField(
                        key: const ValueKey("fontSearch"),
                        controller: _search,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: l10n.studioFontSearch,
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        // Its own, not the page's it opens over.
                        primary: false,
                        itemCount: lines.length,
                        itemBuilder: (context, index) {
                          final line = lines[index];
                          final group = line.group;
                          if (group != null) {
                            final open = _open.contains(group);
                            return PlatformListTile(
                              key: ValueKey(("fontGroup", group)),
                              dense: true,
                              title: Text(
                                line.label,
                                style: theme.textTheme.titleSmall,
                              ),
                              trailing: PlatformGlyph(
                                open ? Icons.expand_less : Icons.expand_more,
                              ),
                              onTap: () => setState(
                                () => open
                                    ? _open.remove(group)
                                    : _open.add(group),
                              ),
                            );
                          }
                          final file = line.file;
                          return PlatformListTile(
                            dense: true,
                            selected: line.family == chosen,
                            title: Text(
                              line.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EditorFont.named(
                                line.family,
                                theme.textTheme.bodyMedium!.copyWith(
                                  color: line.family == chosen
                                      ? context.amped.hot
                                      : context.amped.text,
                                ),
                              ),
                            ),
                            trailing: file == null
                                ? null
                                : PlatformIconButton(
                                    tooltip: l10n.studioFontRemove(line.label),
                                    icon: const PlatformGlyph(
                                      Icons.delete_outline,
                                    ),
                                    onPressed: () async {
                                      await _settings.removeFontFile(file);
                                      if (line.family == chosen) {
                                        _choose(null);
                                      }
                                    },
                                  ),
                            onTap: () => _choose(line.family),
                          );
                        },
                      ),
                    ),
                    PlatformListTile(
                      dense: true,
                      leading: const PlatformGlyph(Icons.file_open_outlined),
                      title: Text(l10n.studioFontLoad),
                      onTap: () => unawaited(_load()),
                    ),
                  ],
                ),
              ),
            ],
            builder: (context, controller, _) => PlatformInkWell(
              key: const ValueKey("fontPicker"),
              onTap: () {
                if (controller.isOpen) return controller.close();
                _search.clear();
                setState(() {});
                controller.open();
              },
              // As wide, and underlined, as the drop-downs below.
              child: Container(
                width: 260,
                height: 48,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: context.amped.controlLine),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        chosen ?? l10n.studioFontOwn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EditorFont.named(
                          chosen,
                          theme.textTheme.bodyMedium!.copyWith(
                            color: context.amped.text,
                          ),
                        ),
                      ),
                    ),
                    const PlatformGlyph(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}
