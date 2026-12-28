import "../contracts/preference_item.dart";

/// Whether a divider goes between `items[index - 1]` and `items[index]`.
///
/// A divider tells one thing from the next. Two toggles run on without one,
/// and a toggle straight after a choice belongs to it (a sort order's
/// "Ascending", or a segmented control), so none goes between them; the divider goes after that
/// toggle instead, where the choice and its toggle end. The phone's toggles are
/// tall tiles, not compact rows, so there [togglesRunOn] is off.
bool dividerBefore(
  List<PreferenceItem> items,
  int index, {
  bool togglesRunOn = true,
}) {
  if (index <= 0) return false;
  final previous = items[index - 1];
  final item = items[index];
  bool followsChoice(PreferenceItem it) =>
      it is PreferenceToggle || it is PreferenceSegmented<Object?>;
  final previousBelongsToChoice =
      followsChoice(previous) &&
      index >= 2 &&
      items[index - 2] is PreferenceChoice<Object?>;
  if (previousBelongsToChoice) return true;
  // What a drop-down's row is followed by to show the pick goes with it.
  if (previous is PreferenceSelect<Object?> && item is PreferenceCustom) {
    return false;
  }
  if (previous is PreferenceChoice<Object?> && followsChoice(item)) {
    return false;
  }
  return !(togglesRunOn &&
      previous is PreferenceToggle &&
      item is PreferenceToggle);
}
