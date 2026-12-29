import "package:amped_highlight/amped_highlight.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

import "highlight.dart";
import "reference.dart";

/// Every class of Maki, folded shut, with its events and functions and what is
/// written about them.
class MakiClassReference extends StatelessComponent {
  const MakiClassReference({super.key});

  @override
  Component build(BuildContext context) {
    final Map<String, String> classes = SkinReference.descriptions("classes");
    final Map<String, String> members = SkinReference.descriptions("members");
    final List<MakiClassInfo> sorted = [...makiClasses.values]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return div([
      for (final MakiClassInfo klass in sorted)
        details(classes: "maki-class", [
          summary([Component.text(klass.name)]),
          if (klass.parent case final String parent)
            p([Component.text("Extends ${makiClasses[parent]?.name ?? parent}.")]),
          if (classes[klass.name.toLowerCase()] case final String about) p([Component.text(about)]),
          ..._members(klass, members, events: true),
          ..._members(klass, members, events: false),
        ]),
    ]);
  }

  List<Component> _members(MakiClassInfo klass, Map<String, String> about, {required bool events}) {
    final listed = [
      for (final member in klass.members.values)
        if (member.name.toLowerCase().startsWith("on") == events) member,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (listed.isEmpty) return const [];
    return [
      h4([Component.text(events ? "Events" : "Functions")]),
      ul([
        for (final member in listed)
          li([
            code([
              RawText(
                highlightedHtml(
                  "${member.name}(${member.paramTypes.join(", ")})"
                  "${member.returns == null ? "" : ": ${member.returns}"}",
                  CodeLanguage.maki,
                ),
              ),
            ]),
            if (about["${klass.name}.${member.name}".toLowerCase()] case final String text) div([Component.text(text)]),
          ]),
      ]),
    ];
  }
}
