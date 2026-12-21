import "package:amped_maki/amped_maki_core.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The Maki language reference, made from the language's class table: every
/// class with the class it extends, its events and its functions with their
/// parameter and return types.
class ReferencePanel extends StatefulWidget {
  const ReferencePanel({super.key});

  @override
  State<ReferencePanel> createState() => _ReferencePanelState();
}

class _ReferencePanelState extends State<ReferencePanel> {
  String _query = "";

  static final List<MakiClassInfo> _classes = [
    ...makiClasses.values,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  bool _matches(MakiClassInfo klass) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return klass.name.toLowerCase().contains(q) ||
        klass.members.values.any((m) => m.name.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final shown = _classes.where(_matches).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Text(
            l10n.skinStudioReference,
            style: theme.textTheme.labelLarge,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 18),
              hintText: l10n.skinStudioSearchReference,
            ),
            onChanged: (value) => setState(() => _query = value.trim()),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: shown.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(l10n.skinStudioNoReferenceMatches),
                )
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, i) => _ClassEntry(
                    klass: shown[i],
                    query: _query,
                  ),
                ),
        ),
      ],
    );
  }
}

class _ClassEntry extends StatelessWidget {
  const _ClassEntry({required this.klass, required this.query});

  final MakiClassInfo klass;
  final String query;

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
          for (final m in events) _Member(member: m),
        ],
        if (functions.isNotEmpty) ...[
          Text(l10n.skinStudioFunctions, style: theme.textTheme.labelMedium),
          for (final m in functions) _Member(member: m),
        ],
      ],
    );
  }
}

class _Member extends StatelessWidget {
  const _Member({required this.member});

  final MakiMemberInfo member;

  @override
  Widget build(BuildContext context) {
    final returns = member.returns == null ? "" : ": ${member.returns}";
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Text(
        "${member.name}(${member.paramTypes.join(", ")})$returns",
        style: const TextStyle(
          fontFamily: "monospace",
          fontFamilyFallback: ["Menlo", "Consolas", "Courier New"],
          fontSize: 12,
        ),
      ),
    );
  }
}
