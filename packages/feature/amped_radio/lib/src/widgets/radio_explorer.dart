import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../bloc/radio_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/radio_localizations.dart";
import "radio_sidebar.dart";
import "station_list.dart";

/// The search field, the lists to pick from and the stations of the one on
/// show.
class RadioExplorer extends StatefulWidget {
  const RadioExplorer({
    required this.state,
    required this.search,
    required this.onPlay,
    required this.onAdd,
    this.showFavorites = true,
    this.stationItems,
    super.key,
  });

  final RadioState state;

  /// What is typed in the search field, which the screen clears when the
  /// list changes.
  final TextEditingController search;
  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  /// What the host adds to a station's menu.
  final List<NativeMenuItem> Function(RadioStation station)? stationItems;

  /// Whether the favorites are one of the lists to pick from.
  final bool showFavorites;

  @override
  State<RadioExplorer> createState() => _RadioExplorerState();
}

class _RadioExplorerState extends State<RadioExplorer> {
  /// How long typing must pause before the search runs.
  static const _searchDelay = Duration(milliseconds: 400);

  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// What is typed filters the list, once the typing pauses.
  void _onChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(
      _searchDelay,
      () => context.read<RadioBloc>().add(RadioSearched(query)),
    );
  }

  /// Enter searches at once, dropping the wait left by the typing.
  void _onSubmitted(String query) {
    _debounce?.cancel();
    context.read<RadioBloc>().add(RadioSearched(query));
  }

  /// A list was picked, so the search text no longer describes the list, and
  /// the typing that led here must not search over the pick.
  void _pickList() {
    _debounce?.cancel();
    widget.search.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RadioLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: PlatformTextField(
            controller: widget.search,
            decoration: InputDecoration(
              hintText: l10n.radioSearchHint,
              prefixIcon: const PlatformGlyph(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _onSubmitted,
          ),
        ),
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: 190,
                child: RadioSidebar(
                  state: widget.state,
                  onPick: _pickList,
                  showFavorites: widget.showFavorites,
                ),
              ),
              const PlatformVerticalDivider(width: 1),
              Expanded(
                child: StationList(
                  state: widget.state,
                  onPlay: widget.onPlay,
                  onAdd: widget.onAdd,
                  stationItems: widget.stationItems,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
