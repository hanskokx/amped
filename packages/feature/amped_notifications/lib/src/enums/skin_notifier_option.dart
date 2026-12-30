/// The options a modern skin's own notifier has besides when it shows, as the
/// skin names them.
enum SkinNotifierOption {
  fullscreen("Disable in fullscreen"),
  artwork("Show Now Playing Artwork"),
  fadeIn("Notifications fade in time"),
  hold("Notifications display time"),
  fadeOut("Notifications fade out time");

  const SkinNotifierOption(this.option);

  /// The skin's name for it.
  final String option;
}
