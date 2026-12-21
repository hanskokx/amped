import "package:amped_core/amped_core.dart";
import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../bloc/dvd_match_bloc.dart";
import "../classes/dvd_disc.dart";
import "../classes/movie_match.dart";
import "../generated/dvd_localizations.dart";
import "../screens/dvd_match_screen.dart";

/// The way into the window that picks which film a DVD is: the host says
/// how to search and what choosing means.
class DvdMatchFlow extends StatelessWidget {
  const DvdMatchFlow({
    required this.disc,
    required this.search,
    required this.onPick,
    required this.onName,
    required this.onClose,
    super.key,
  });

  final DvdDisc disc;

  /// Searches for films by a title.
  final Future<Result<List<MovieMatch>, AppError>> Function(String query)
  search;

  /// Keeps [film] as the disc's. The window is closed after.
  final void Function(MovieMatch film) onPick;

  /// Names the disc with a title of the user's own. The window is closed
  /// after.
  final void Function(String title) onName;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [DvdLocalizations.delegate],
    child: BlocProvider(
      create: (_) => DvdMatchBloc(search: search, candidates: disc.candidates),
      child: DvdMatchScreen(
        initialQuery: titleFromLabel(disc.disc.volumeName) ?? disc.title,
        unsure: disc.known == DvdFilmKnown.no && disc.candidates.length > 1,
        onPick: (film) {
          onPick(film);
          onClose();
        },
        onName: (title) {
          onName(title);
          onClose();
        },
        onCancel: onClose,
      ),
    ),
  );
}
