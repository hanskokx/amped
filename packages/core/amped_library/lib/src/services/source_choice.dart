import "combined_library.dart";

/// What the user is asked when an item is in several sources.
class SourcePromptRequest {
  const SourcePromptRequest({
    required this.item,
    required this.remaining,
  });

  /// The item, with a copy for each source that has it.
  final CombinedItem item;

  /// How many more items of the action are still to be chosen for, not
  /// counting this one (those that have more than one source).
  final int remaining;

  List<SourcedTrack> get options => item.variants;
}

/// The user's answer: the source to take the item from, and whether to take
/// the following items of the action from it too when they have it.
class ChosenSource {
  const ChosenSource(this.sourceId, {this.remember = false});

  final String sourceId;
  final bool remember;
}

/// Asks the user which source to take [request]'s item from. Null cancels the
/// whole action.
typedef SourcePrompt = Future<ChosenSource?> Function(
  SourcePromptRequest request,
);

/// Settles which source each item of an action (play, enqueue, download) is
/// taken from. It knows nothing of what the action does, so any of them can
/// call it first and carry on with the paths it returns.
class SourceChoiceResolver {
  const SourceChoiceResolver({required this.itemAt, required this.ask});

  /// The combined item that has a copy at a path, or null for a path that is
  /// in no combined library.
  final CombinedItem? Function(String path) itemAt;

  final SourcePrompt ask;

  /// The paths to act on for [paths]: a path of an item that one source has
  /// stays; a path of an item several sources have becomes the path of the
  /// copy the user chose. Each item appears once, in the order given. Null
  /// when the user cancelled, so that nothing is done.
  ///
  /// A remembered choice lasts for this call only.
  Future<List<String>?> resolve(
    List<String> paths, {
    String? preferredSourceId,
  }) async {
    final seen = <CombinedItem>{};
    final ordered = <({String path, CombinedItem? item})>[];
    for (final path in paths) {
      final item = itemAt(path);
      if (item != null && !seen.add(item)) continue;
      ordered.add((path: path, item: item));
    }
    var pending = ordered.where((e) => e.item?.hasChoice ?? false).length;
    String? remembered = preferredSourceId;
    final result = <String>[];
    for (final entry in ordered) {
      final item = entry.item;
      if (item == null || !item.hasChoice) {
        result.add(entry.path);
        continue;
      }
      pending--;
      final taken = remembered == null ? null : item.from(remembered);
      if (taken != null) {
        result.add(taken.path);
        continue;
      }
      final choice = await ask(
        SourcePromptRequest(item: item, remaining: pending),
      );
      if (choice == null) return null;
      final chosen = item.from(choice.sourceId) ?? item.primary;
      if (choice.remember) remembered = chosen.sourceId;
      result.add(chosen.path);
    }
    return result;
  }
}
