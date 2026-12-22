import "package:amped_maki/amped_maki_core.dart";

// A comment, a string, the start of a tag with its name, or a word followed
// by `=`.
final RegExp _part = RegExp(
  r"""(<!--[\s\S]*?(?:-->|$))|("[^"<]*"?|'[^'<]*'?)|</?[\w:.-]*|/?>|([\w:.#-]+)(?=\s*=)""",
);

/// The parts of the XML [source] that are colored, in the kinds of the script
/// colors: a tag's name as a keyword, an attribute's name as a type.
List<MakiToken> tokenizeXml(String source) {
  final tokens = <MakiToken>[];
  // Quotes and words mean something only inside a tag.
  var inTag = false;
  for (final match in _part.allMatches(source)) {
    final text = match[0]!;
    final MakiTokenKind? kind;
    if (match[1] != null) {
      kind = MakiTokenKind.comment;
    } else if (text.startsWith("<")) {
      kind = MakiTokenKind.keyword;
      inTag = true;
    } else if (text.endsWith(">")) {
      kind = MakiTokenKind.keyword;
      inTag = false;
    } else if (!inTag) {
      kind = null;
    } else {
      kind = match[2] != null ? MakiTokenKind.string : MakiTokenKind.type;
    }
    if (kind != null) {
      tokens.add(MakiToken(kind, match.start, text.length));
    }
  }
  return tokens;
}
