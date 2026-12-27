import "dart:async";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "../generated/skin_studio_localizations.dart";
import "../reference/reference_library.dart";
import "sheet_figure.dart";

/// The reference: how-to guides, and the Maki language made from its class
/// table, with every class, the class it extends, its events and functions,
/// and what is written about them.
class ReferencePanel extends StatefulWidget {
  const ReferencePanel({
    this.kind = SkinKind.modern,
    this.bundle,
    this.onOpenInTab,
    this.request,
    super.key,
  });

  /// The kind of skin being made, which decides what is shown.
  final SkinKind kind;

  /// The class asked for.
  final GuideRequest? request;

  /// Puts the reference in a tab; null where it is in one.
  final VoidCallback? onOpenInTab;

  /// Where the guides and descriptions are read from; the app's when null.
  final AssetBundle? bundle;

  @override
  State<ReferencePanel> createState() => _ReferencePanelState();
}

class _ReferencePanelState extends State<ReferencePanel> {
  ReferenceLibrary _library = const ReferenceLibrary.empty();
  String? _language;

  static final List<MakiClassInfo> _classes = [
    ...makiClasses.values,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (language == _language) return;
    _language = language;
    unawaited(_load(language));
  }

  Future<void> _load(String language) async {
    final library = await ReferenceLibrary.load(
      widget.bundle ?? DefaultAssetBundle.of(context),
      language,
    );
    if (mounted) setState(() => _library = library);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final classic = widget.kind == SkinKind.classic;
    return StudioGuide(
      // A guide of one kind of skin is left when the project changes.
      key: ValueKey(widget.kind),
      title: l10n.skinStudioReference,
      request: widget.request,
      searchLabel: l10n.skinStudioSearchReference,
      noMatches: l10n.skinStudioNoReferenceMatches,
      highlight: (code) => _colored(code, context.amped),
      // Only the guides link, and to each other.
      onLink: (_) {},
      actions: [
        if (widget.onOpenInTab case final open?)
          ToolButton(
            label: l10n.skinStudioOpenInTab,
            icon: StudioIcon.open,
            atEnd: true,
            onPressed: open,
          ),
      ],
      sections: [
        GuideSection(
          label: l10n.skinStudioGuides,
          allLabel: l10n.skinStudioAllGuides,
          topics: [
            for (final id in classic ? classicGuideIds : modernGuideIds)
              if (_library.guide(id) case final guide?) _guide(guide),
          ],
        ),
        // A classic skin has no scripts, so no classes to look up.
        if (!classic)
          GuideSection(
            label: l10n.skinStudioClasses,
            allLabel: l10n.skinStudioAllClasses,
            topics: [for (final klass in _classes) _class(klass, l10n)],
          ),
      ],
    );
  }

  // A guide, with the pictures of the sheets it names.
  GuideTopic _guide(Guide guide) => GuideTopic(
    id: guide.id,
    title: guide.title,
    markdown: guide.markdown,
    article: (context, style, onLink) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in guideParts(guide.markdown))
          if (part.sheet case final sheet?)
            SheetFigure(key: ValueKey(sheet), sheet: sheet)
          else
            MarkdownView(
              markdown: part.markdown!,
              style: style,
              onLink: onLink,
            ),
      ],
    ),
  );

  GuideTopic _class(MakiClassInfo klass, SkinStudioLocalizations l10n) {
    final members = [...klass.members.values]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final parent = klass.parent == null
        ? null
        : (makiClasses[klass.parent]?.name ?? klass.parent);
    final extending = parent == null ? null : l10n.skinStudioExtends(parent);
    final text = StringBuffer("# ${klass.name}\n");
    if (extending != null) text.write("\n$extending\n");
    for (final (heading, events) in [
      (l10n.skinStudioEvents, true),
      (l10n.skinStudioFunctions, false),
    ]) {
      final listed = [
        for (final m in members)
          if (m.name.toLowerCase().startsWith("on") == events) m,
      ];
      if (listed.isEmpty) continue;
      text.write("\n## $heading\n\n");
      for (final m in listed) {
        final returns = m.returns == null ? "" : ": ${m.returns}";
        text.writeln("- `${m.name}(${m.paramTypes.join(", ")})$returns`");
        if (_library.describe(klass.name, m.name) case final description?) {
          text.writeln("\n  $description");
        }
      }
    }
    return GuideTopic(
      id: klass.name,
      title: klass.name,
      markdown: text.toString(),
      note: (query) {
        final found = [
          if (query.isNotEmpty)
            for (final m in members)
              if (m.name.toLowerCase().contains(query.toLowerCase())) m.name,
        ];
        return found.isEmpty ? extending : found.join(", ");
      },
    );
  }
}

/// [code] in the editor's colors, XML or Maki by how it starts. A name that
/// is called, as in a member's signature, is set apart too.
List<InlineSpan> _colored(String code, AmpedPalette palette) {
  final language = code.trimLeft().startsWith("<")
      ? CodeLanguage.xml
      : CodeLanguage.maki;
  final spans = <InlineSpan>[];
  var at = 0;
  void plain(int to) {
    final text = code.substring(at, to);
    var from = 0;
    if (language == CodeLanguage.maki) {
      for (final call in _called.allMatches(text)) {
        spans
          ..add(TextSpan(text: text.substring(from, call.start)))
          ..add(
            TextSpan(
              text: call[0],
              style: TextStyle(color: palette.syntax["control"]),
            ),
          );
        from = call.end;
      }
    }
    if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
  }

  for (final span in language.highlight(code)) {
    plain(span.start);
    spans.add(
      TextSpan(
        text: code.substring(span.start, span.end),
        style: TextStyle(color: palette.syntax[span.kind]),
      ),
    );
    at = span.end;
  }
  plain(code.length);
  return spans;
}

final RegExp _called = RegExp(r"\b[A-Za-z_]\w*(?=\()");
