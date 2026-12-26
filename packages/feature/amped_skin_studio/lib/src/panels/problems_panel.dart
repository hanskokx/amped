import "package:amped_maki/amped_maki_core.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The problems found: the compiler's in the script shown and, once the
/// project has been checked, everything wrong with the skin. A tap on one
/// that names a file goes to it.
class ProblemsPanel extends StatelessWidget {
  const ProblemsPanel({
    required this.problems,
    required this.onGoTo,
    this.issues = const [],
    super.key,
  });

  final List<MakiDiagnostic> problems;
  final List<SkinIssue> issues;
  final void Function(String path, int line, int column) onGoTo;

  /// How many problems the panel lists for [problems] and [issues].
  static int count(List<MakiDiagnostic> problems, List<SkinIssue> issues) =>
      issues.length + problems.where((d) => !_listed(d, issues)).length;

  // The check compiles too, so a problem of the shown script it has already
  // listed is not listed again.
  static bool _listed(MakiDiagnostic d, List<SkinIssue> issues) => issues.any(
    (i) =>
        i.path == d.path &&
        i.line == d.line &&
        i.column == d.column &&
        i.subject == d.message,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final found = [
      for (final issue in issues)
        _Problem(
          error: issue.severity == SkinIssueSeverity.error,
          message: _message(l10n, issue),
          path: issue.path,
          line: issue.line,
          column: issue.column,
        ),
      for (final d in problems)
        if (!_listed(d, issues))
          _Problem(
            error: d.severity == MakiSeverity.error,
            message: d.message,
            path: d.path ?? "",
            line: d.line,
            column: d.column,
          ),
    ];
    if (found.isEmpty) {
      return Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            l10n.skinStudioNoProblems,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    }
    return ListView(
      children: [
        for (final problem in found)
          _ProblemRow(problem: problem, onGoTo: onGoTo),
      ],
    );
  }

  static String _message(SkinStudioLocalizations l10n, SkinIssue issue) {
    final file = issue.path.split("/").last;
    final subject = issue.subject ?? "";
    final found = issue.found ?? "";
    return switch (issue.code) {
      SkinIssueCode.noSkinXml => l10n.skinStudioIssueNoSkinXml,
      SkinIssueCode.xmlDeclarationNotFirst =>
        l10n.skinStudioIssueXmlDeclaration,
      SkinIssueCode.xmlSecondRoot => l10n.skinStudioIssueXmlSecondRoot(
        issue.subject!,
      ),
      SkinIssueCode.xmlUnclosed => l10n.skinStudioIssueXmlUnclosed(
        issue.subject!,
      ),
      SkinIssueCode.xmlUnopened => l10n.skinStudioIssueXmlUnopened(
        issue.subject!,
      ),
      SkinIssueCode.xmlUnterminated => l10n.skinStudioIssueXmlUnterminated,
      SkinIssueCode.missingReference => l10n.skinStudioIssueMissingFile(
        subject,
      ),
      SkinIssueCode.scriptNotCompiled => l10n.skinStudioIssueNotCompiled(
        subject.split("/").last,
      ),
      SkinIssueCode.unrecognizedFile => l10n.skinStudioIssueUnused(file),
      SkinIssueCode.emptySkin => l10n.skinStudioIssueEmpty,
      SkinIssueCode.missingName => l10n.skinStudioIssueNoName,
      SkinIssueCode.sheetTooSmall => l10n.skinStudioIssueTooSmall(
        file,
        found,
        subject,
      ),
      SkinIssueCode.sheetIncomplete => l10n.skinStudioIssueIncomplete(
        file,
        found,
        subject,
      ),
      SkinIssueCode.unreadableImage => l10n.skinStudioIssueUnreadable(file),
      // What the compiler says, as in the editor.
      SkinIssueCode.scriptError || SkinIssueCode.scriptWarning => subject,
      SkinIssueCode.scriptOutOfDate => l10n.skinStudioIssueOutOfDate(
        subject.split("/").last,
      ),
    };
  }
}

class _Problem {
  const _Problem({
    required this.error,
    required this.message,
    required this.path,
    this.line,
    this.column,
  });

  final bool error;
  final String message;

  /// The file it is in, or empty when it is about the skin as a whole.
  final String path;
  final int? line;
  final int? column;
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.problem, required this.onGoTo});

  final _Problem problem;
  final void Function(String path, int line, int column) onGoTo;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final file = problem.path.split("/").last;
    return PlatformInkWell(
      onTap: problem.path.isEmpty
          ? null
          : () => onGoTo(problem.path, problem.line ?? 1, problem.column ?? 1),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: Row(
          children: [
            PlatformGlyph(
              problem.error ? Icons.error_outline : Icons.warning_amber,
              semanticLabel: problem.error ? null : l10n.skinStudioWarning,
              size: 16,
              color: problem.error
                  ? theme.colorScheme.error
                  : theme.colorScheme.tertiary,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(problem.message)),
            if (file.isNotEmpty)
              Text(
                problem.line == null
                    ? file
                    : l10n.skinStudioProblemPlace(file, problem.line!),
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
