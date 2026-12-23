import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "../bloc/radio_bloc.dart";
import "../classes/radio_station.dart";
import "../generated/radio_localizations.dart";
import "../widgets/radio_explorer.dart";
import "../widgets/station_list.dart";

/// What the Media Library shows for its radio sources: [favorites] lists the
/// stations the user kept, and the other page browses and searches the
/// directory. Both read the same [RadioBloc], so a favorite kept in one shows
/// in the other.
class RadioLibraryFlow extends StatefulWidget {
  const RadioLibraryFlow({
    required this.bloc,
    required this.favorites,
    required this.onPlay,
    required this.onAdd,
    required this.foreground,
    required this.background,
    required this.accent,
    this.onShowChoices,
    super.key,
  });

  final RadioBloc bloc;

  /// Whether this is the page of the favorites.
  final bool favorites;

  /// The user chose to listen to a station now.
  final ValueChanged<RadioStation> onPlay;

  /// The user chose to add a station to the playlist.
  final ValueChanged<RadioStation> onAdd;

  /// The colors of the text, the page and what is picked, from the skin the
  /// library wears.
  /// Shows a station's menu natively, for a host with no [Navigator] to open
  /// one in.
  final void Function(List<NativeMenuItem> choices)? onShowChoices;

  final Color foreground;
  final Color background;
  final Color accent;

  @override
  State<RadioLibraryFlow> createState() => _RadioLibraryFlowState();
}

class _RadioLibraryFlowState extends State<RadioLibraryFlow> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    final bloc = widget.bloc;
    if (!bloc.state.ready) bloc.add(const RadioStarted());
    // The favorites are a page of their own, so the browser never opens on
    // them.
    if (!widget.favorites && bloc.state.list == RadioList.favorites) {
      bloc.add(const RadioTopChosen());
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  ThemeData get _theme {
    final brightness = ThemeData.estimateBrightnessForColor(widget.background);
    return ThemeData(
      brightness: brightness,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: widget.accent,
            brightness: brightness,
          ).copyWith(
            primary: widget.accent,
            surface: widget.background,
            onSurface: widget.foreground,
            onSurfaceVariant: widget.foreground,
          ),
      scaffoldBackgroundColor: widget.background,
      dividerColor: widget.foreground.withValues(alpha: 0.25),
      listTileTheme: ListTileThemeData(
        textColor: widget.foreground,
        iconColor: widget.foreground,
        selectedColor: widget.accent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [RadioLocalizations.delegate],
    child: Theme(
      data: _theme,
      child: Material(
        color: widget.background,
        child: BlocProvider.value(
          value: widget.bloc,
          child: BlocBuilder<RadioBloc, RadioState>(
            builder: (context, state) {
              if (!state.ready) {
                return const Center(child: CircularProgressIndicator());
              }
              if (widget.favorites) {
                return StationList(
                  state: state.copyWith(
                    list: RadioList.favorites,
                    loading: false,
                    error: null,
                  ),
                  onPlay: widget.onPlay,
                  onAdd: widget.onAdd,
                  onShowChoices: widget.onShowChoices,
                );
              }
              return RadioExplorer(
                state: state,
                search: _search,
                onPlay: widget.onPlay,
                onAdd: widget.onAdd,
                onShowChoices: widget.onShowChoices,
                showFavorites: false,
              );
            },
          ),
        ),
      ),
    ),
  );
}
