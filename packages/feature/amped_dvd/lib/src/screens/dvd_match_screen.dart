import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/dvd_match_bloc.dart";
import "../classes/movie_match.dart";
import "../generated/dvd_localizations.dart";

/// The window that picks which film a disc is, or names it by hand.
class DvdMatchScreen extends StatefulWidget {
  const DvdMatchScreen({
    required this.initialQuery,
    required this.unsure,
    required this.onPick,
    required this.onName,
    required this.onCancel,
    super.key,
  });

  /// What the search field starts with: the title the volume label says.
  final String initialQuery;

  /// Whether to tell the user that several films fit and none was chosen.
  final bool unsure;

  final ValueChanged<MovieMatch> onPick;

  /// Called with the text typed, to name the disc with it.
  final ValueChanged<String> onName;
  final VoidCallback onCancel;

  @override
  State<DvdMatchScreen> createState() => _DvdMatchScreenState();
}

class _DvdMatchScreenState extends State<DvdMatchScreen> {
  late final TextEditingController _query = TextEditingController(
    text: widget.initialQuery,
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() => context.read<DvdMatchBloc>().add(
    DvdMatchSearched(_query.text),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = DvdLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.unsure)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(l10n.dvdChooseUnsure),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  autofocus: true,
                  decoration: InputDecoration(hintText: l10n.dvdChooseHint),
                  onSubmitted: (_) => _search(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _search,
                child: Text(l10n.dvdChooseSearch),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: BlocBuilder<DvdMatchBloc, DvdMatchState>(
              builder: (context, state) => switch (state.phase) {
                DvdMatchPhase.searching => const Center(
                  child: CircularProgressIndicator(),
                ),
                DvdMatchPhase.failed => Center(
                  child: Text(l10n.dvdChooseFailed),
                ),
                _ when state.results.isEmpty => Center(
                  child: Text(l10n.dvdChooseNone),
                ),
                _ => ListView(
                  children: [
                    for (final film in state.results)
                      ListTile(
                        title: Text(
                          film.year == null
                              ? film.title
                              : l10n.dvdFilmYear(film.title, film.year!),
                        ),
                        subtitle: film.description == null
                            ? null
                            : Text(film.description!),
                        onTap: () => widget.onPick(film),
                      ),
                  ],
                ),
              },
            ),
          ),
          Text(
            l10n.dvdChooseSource,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: widget.onCancel,
                child: Text(l10n.dvdChooseCancel),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () {
                  final name = _query.text.trim();
                  if (name.isNotEmpty) widget.onName(name);
                },
                child: Text(l10n.dvdChooseUseTyped),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
