import "package:amped_maki/amped_maki_core.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The problems the compiler found: each with its file and line, a tap going
/// to it.
class ProblemsPanel extends StatelessWidget {
  const ProblemsPanel({
    required this.problems,
    required this.onGoTo,
    super.key,
  });

  final List<MakiDiagnostic> problems;
  final void Function(MakiDiagnostic problem) onGoTo;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: Text(
            l10n.skinStudioProblems,
            style: theme.textTheme.labelLarge,
          ),
        ),
        Expanded(
          child: problems.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(l10n.skinStudioNoProblems),
                )
              : ListView(
                  children: [
                    for (final problem in problems)
                      InkWell(
                        onTap: () => onGoTo(problem),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                problem.severity == MakiSeverity.error
                                    ? Icons.error_outline
                                    : Icons.warning_amber,
                                semanticLabel:
                                    problem.severity == MakiSeverity.error
                                    ? null
                                    : l10n.skinStudioWarning,
                                size: 16,
                                color: problem.severity == MakiSeverity.error
                                    ? theme.colorScheme.error
                                    : theme.colorScheme.tertiary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(problem.message)),
                              if (problem.line != null)
                                Text(
                                  l10n.skinStudioProblemPlace(
                                    (problem.path ?? "").split("/").last,
                                    problem.line!,
                                  ),
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
