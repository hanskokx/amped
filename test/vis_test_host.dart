import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/player_vis_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_visualization/amped_visualization.dart";

/// A [VisHost] over a [player], with its settings in memory.
class TestVisHost extends VisHost {
  TestVisHost(this.player, {KeyValueStore? store, super.presets})
    : super(PlayerVisSource(player), store: store ?? MemoryKeyValueStore());

  final PlayerState player;
}
