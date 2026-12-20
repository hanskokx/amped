import "package:amped_core/amped_core.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/shoutcast_bloc.dart";
import "../classes/shoutcast_station.dart";
import "../generated/shoutcast_localizations.dart";
import "../widgets/shoutcast_key_form.dart";
import "../widgets/shoutcast_sidebar.dart";
import "../widgets/station_list.dart";

/// The explorer: asks for the developer key until there is one, then shows
/// the search, the genres and the list of stations.
class ShoutcastScreen extends StatefulWidget {
  const ShoutcastScreen({
    required this.onPlay,
    required this.onAdd,
    super.key,
  });

  final ValueChanged<ShoutcastStation> onPlay;
  final ValueChanged<ShoutcastStation> onAdd;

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
        if (!state.hasKey || refused) {
          return ShoutcastKeyForm(
            error: refused ? l10n.shoutcastKeyRefused : null,
            onSave: (key) =>
                context.read<ShoutcastBloc>().add(ShoutcastKeySaved(key)),
          );
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      decoration: InputDecoration(
                        hintText: l10n.shoutcastSearchHint,
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (query) => context.read<ShoutcastBloc>().add(
                        ShoutcastSearched(query),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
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
              child: Row(
                children: [
                  SizedBox(
                    width: 190,
                    child: ShoutcastSidebar(
                      state: state,
                      onPick: _clearSearch,
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: StationList(
                      state: state,
                      onPlay: widget.onPlay,
                      onAdd: widget.onAdd,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _clearSearch() => _search.clear();
}
