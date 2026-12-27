import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../bloc/radio_bloc.dart";
import "../classes/radio_station.dart";
import "../widgets/radio_explorer.dart";

/// The explorer: shows the search, the genres and the list of stations once
/// the favorites are read.
class RadioScreen extends StatefulWidget {
  const RadioScreen({
    required this.onPlay,
    required this.onAdd,
    this.stationItems,
    super.key,
  });

  final ValueChanged<RadioStation> onPlay;
  final ValueChanged<RadioStation> onAdd;

  /// What the host adds to a station's menu.
  final List<NativeMenuItem> Function(RadioStation station)? stationItems;

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    final bloc = context.read<RadioBloc>();
    if (!bloc.state.ready) bloc.add(const RadioStarted());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<RadioBloc, RadioState>(
    builder: (context, state) {
      if (!state.ready) {
        return const Center(child: PlatformProgressRing());
      }
      return RadioExplorer(
        state: state,
        search: _search,
        onPlay: widget.onPlay,
        onAdd: widget.onAdd,
        stationItems: widget.stationItems,
      );
    },
  );
}
