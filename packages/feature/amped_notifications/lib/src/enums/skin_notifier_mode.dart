/// When a modern skin's own notifier shows, as the skin's options name it
/// (Amped Modern's Options > Notifications).
enum SkinNotifierMode {
  always("Show always"),
  windowshade("Show with windowshade and when minimized"),
  minimized("Show only when minimized"),
  never("Never show");

  const SkinNotifierMode(this.option);

  /// The skin option that is on for this mode.
  final String option;
}
