import "../contracts/preference_item.dart";

/// Whether a divider goes between `items[index - 1]` and `items[index]`.
///
/// A divider tells one thing from the next. Two toggles run on without one,
/// and a toggle straight after a choice belongs to it (a sort order's
/// "Ascending"), so none goes between them; the divider goes after that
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
  final previousBelongsToChoice =
      previous is PreferenceToggle &&
      index >= 2 &&
      items[index - 2] is PreferenceChoice<Object?>;
  if (previousBelongsToChoice) return true;
  if (previous is PreferenceChoice<Object?> && item is PreferenceToggle) {
    return false;
  }
  return !(togglesRunOn &&
      previous is PreferenceToggle &&
      item is PreferenceToggle);
}
