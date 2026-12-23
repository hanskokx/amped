import "dart:async";

import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "../reference/guide_style.dart";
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
    super.key,
  });

  /// The kind of skin being made, which decides what is shown.
  final SkinKind kind;

  /// Puts the reference in a tab; null where it is in one.
  final VoidCallback? onOpenInTab;

  /// Where the guides and descriptions are read from; the app's when null.
  final AssetBundle? bundle;

  @override
  State<ReferencePanel> createState() => _ReferencePanelState();
}

/// The two halves of the reference.
enum _Part { guides, classes }

class _ReferencePanelState extends State<ReferencePanel> {
  String _query = "";
  _Part _part = _Part.guides;
  // The guide being read, or null for the list.
  String? _guide;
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

  // A guide of the other kind of skin is left when the project changes.
  @override
  void didUpdateWidget(ReferencePanel old) {
    super.didUpdateWidget(old);
    if (old.kind != widget.kind) {
      _part = _Part.guides;
      _guide = null;
    }
  }

  bool _matches(MakiClassInfo klass) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return klass.name.toLowerCase().contains(q) ||
        klass.members.values.any((m) => m.name.toLowerCase().contains(q));
  }

  // A link from one guide to another.
  void _follow(String href) {
    if (_library.guide(href) != null) setState(() => _guide = href);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final guide = _guide == null ? null : _library.guide(_guide!);
    final classic = widget.kind == SkinKind.classic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelHeader(
          title: l10n.skinStudioReference,
          actions: [
            if (widget.onOpenInTab != null)
              IconButton(
                tooltip: l10n.skinStudioOpenInTab,
                icon: const Icon(Icons.open_in_new, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: widget.onOpenInTab,
              ),
          ],
        ),
        // A classic skin has no scripts, so no classes to look up.
        if (!classic) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: StudioTabs(
              labels: [l10n.skinStudioGuides, l10n.skinStudioClasses],
              selected: _part.index,
              onSelected: (i) => setState(() {
                _part = _Part.values[i];
                _guide = null;
              }),
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (guide == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextFormField(
              key: ValueKey(_part),
              initialValue: _query,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 18),
                hintText: l10n.skinStudioSearchReference,
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextButton.icon(
              onPressed: () => setState(() => _guide = null),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: Text(l10n.skinStudioAllGuides),
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: switch (_part) {
            _Part.classes => _ClassList(
              classes: _classes.where(_matches).toList(),
              query: _query,
              library: _library,
            ),
            _Part.guides when guide != null => SingleChildScrollView(
              key: ValueKey(guide.id),
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final part in guideParts(guide.markdown))
                    if (part.sheet case final sheet?)
                      SheetFigure(key: ValueKey(sheet), sheet: sheet)
                    else
                      MarkdownView(
                        markdown: part.markdown!,
                        style: guideStyle(theme),
                        onLink: _follow,
                      ),
                ],
              ),
            ),
            _Part.guides => _GuideList(
              guides: [
                for (final id in classic ? classicGuideIds : modernGuideIds)
                  if (_library.guide(id) case final g?
                      when g.markdown.toLowerCase().contains(
                        _query.toLowerCase(),
                      ))
                    g,
              ],
              loaded: _library.guides.isNotEmpty,
              onOpen: (id) => setState(() => _guide = id),
            ),
          },
        ),
      ],
    );
  }
}

/// The guides, by their titles.
class _GuideList extends StatelessWidget {
  const _GuideList({
    required this.guides,
    required this.loaded,
    required this.onOpen,
  });

  final List<Guide> guides;
  final bool loaded;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    if (loaded && guides.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(l10n.skinStudioNoReferenceMatches),
      );
    }
    return ListView(
      children: [
        for (final guide in guides)
          ListTile(
            dense: true,
            title: Text(guide.title),
            onTap: () => onOpen(guide.id),
          ),
      ],
    );
  }
}

/// The classes of the language that match the search.
class _ClassList extends StatelessWidget {
  const _ClassList({
    required this.classes,
    required this.query,
    required this.library,
  });

  final List<MakiClassInfo> classes;
  final String query;
  final ReferenceLibrary library;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    if (classes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(l10n.skinStudioNoReferenceMatches),
      );
    }
    return ListView.builder(
      itemCount: classes.length,
      itemBuilder: (context, i) =>
          _ClassEntry(klass: classes[i], query: query, library: library),
    );
  }
}

class _ClassEntry extends StatelessWidget {
  const _ClassEntry({
    required this.klass,
    required this.query,
    required this.library,
  });

  final MakiClassInfo klass;
  final String query;
  final ReferenceLibrary library;

  String? _describe(MakiMemberInfo member) =>
      library.describe(klass.name, member.name);

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final q = query.toLowerCase();
    final members = [
      for (final m in klass.members.values)
        if (q.isEmpty ||
            klass.name.toLowerCase().contains(q) ||
            m.name.toLowerCase().contains(q))
          m,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final events = [
      for (final m in members)
        if (m.name.toLowerCase().startsWith("on")) m,
    ];
    final functions = [
      for (final m in members)
        if (!m.name.toLowerCase().startsWith("on")) m,
    ];
    final parent = klass.parent == null
        ? null
        : (makiClasses[klass.parent]?.name ?? klass.parent);
    return ExpansionTile(
      key: PageStorageKey<String>(klass.name),
      expandedAlignment: Alignment.centerLeft,
      initiallyExpanded: q.isNotEmpty,
      dense: true,
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(klass.name),
      subtitle: parent == null ? null : Text(l10n.skinStudioExtends(parent)),
      childrenPadding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (events.isNotEmpty) ...[
          Text(l10n.skinStudioEvents, style: theme.textTheme.labelMedium),
          for (final m in events) _Member(member: m, description: _describe(m)),
        ],
        if (functions.isNotEmpty) ...[
          Text(l10n.skinStudioFunctions, style: theme.textTheme.labelMedium),
          for (final m in functions)
            _Member(member: m, description: _describe(m)),
        ],
      ],
    );
  }
}

class _Member extends StatelessWidget {
  const _Member({required this.member, required this.description});

  final MakiMemberInfo member;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final returns = member.returns == null ? "" : ": ${member.returns}";
    final description = this.description;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${member.name}(${member.paramTypes.join(", ")})$returns",
            style: const TextStyle(
              fontFamily: "monospace",
              fontFamilyFallback: ["Menlo", "Consolas", "Courier New"],
              fontSize: 12,
            ),
          ),
          if (description != null)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                description,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
