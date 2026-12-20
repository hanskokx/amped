import "package:amped_core/amped_core.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/shoutcast_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/shoutcast_localizations.dart";
import "../widgets/shoutcast_explorer.dart";
import "../widgets/shoutcast_key_form.dart";

/// The explorer: asks for the developer key until there is one, then shows
/// the search, the genres and the list of stations.
class ShoutcastScreen extends StatefulWidget {
  const ShoutcastScreen({
    required this.onPlay,
    required this.onAdd,
    super.key,
  });

  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  @override
  State<ShoutcastScreen> createState() => _ShoutcastScreenState();
}

class _ShoutcastScreenState extends State<ShoutcastScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    final bloc = context.read<ShoutcastBloc>();
    if (!bloc.state.ready) bloc.add(const ShoutcastStarted());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ShoutcastLocalizations.of(context);
    return BlocBuilder<ShoutcastBloc, ShoutcastState>(
      builder: (context, state) {
        if (!state.ready) {
          return const Center(child: CircularProgressIndicator());
        }
        final refused = state.error is AuthError;
        final asksKey =
            state.source == ShoutcastSource.shoutcast &&
            (!state.hasKey || refused);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(
                children: [
                  SegmentedButton<ShoutcastSource>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: ShoutcastSource.radioBrowser,
                        label: Text(l10n.shoutcastSourceRadioBrowser),
                      ),
                      ButtonSegment(
                        value: ShoutcastSource.shoutcast,
                        label: Text(l10n.shoutcastSourceShoutcast),
                      ),
                    ],
                    selected: {state.source},
                    onSelectionChanged: (picked) {
                      _search.clear();
                      context.read<ShoutcastBloc>().add(
                        ShoutcastSourceChosen(picked.single),
                      );
                    },
                  ),
                  const Spacer(),
                  if (state.source == ShoutcastSource.shoutcast && state.hasKey)
                    TextButton(
                      onPressed: () => context.read<ShoutcastBloc>().add(
                        const ShoutcastKeyForgotten(),
                      ),
                      child: Text(l10n.shoutcastKeyForget),
                    ),
                ],
              ),
            ),
            Expanded(
              child: asksKey
                  ? ShoutcastKeyForm(
                      error: refused ? l10n.shoutcastKeyRefused : null,
                      onSave: (key) => context.read<ShoutcastBloc>().add(
                        ShoutcastKeySaved(key),
                      ),
                    )
                  : ShoutcastExplorer(
                      state: state,
                      search: _search,
                      onPlay: widget.onPlay,
                      onAdd: widget.onAdd,
                    ),
            ),
          ],
        );
      },
    );
  }
}
