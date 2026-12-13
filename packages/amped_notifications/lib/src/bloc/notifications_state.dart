part of "notifications_bloc.dart";

/// The notification settings, and where Amped's own popup is.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsState with NotificationsStateMappable {
  const NotificationsState({
    this.enabledSetting = true,
    this.native = false,
    this.position = NotificationPosition.bottomRight,
    this.episodeClick = EpisodeClickAction.nothing,
    this.newEpisodeNotificationsEnabled = true,
    this.shown = false,
    this.revealed = false,
    this.modeBeforeOff = SkinNotifierMode.always,
    this.revision = 0,
  });

  /// The saved setting. What shows is [NotificationsBloc.enabled], which also
  /// follows a modern skin's own option.
  final bool enabledSetting;

  /// Whether the notification comes from the operating system instead of
  /// Amped's own popup (or a modern skin's notifier).
  final bool native;

  /// Where Amped's own notification appears on the screen.
  final NotificationPosition position;

  /// What clicking the notification of new episodes does.
  final EpisodeClickAction episodeClick;

  /// Whether notifications are shown when podcast episodes are found.
  final bool newEpisodeNotificationsEnabled;

  /// Whether the popup's window shows.
  final bool shown;

  /// Whether the popup is out (true while it is up, false while it slides
  /// away before its window hides).
  final bool revealed;

  /// What the skin's notifier was on before notifications were turned off.
  final SkinNotifierMode modeBeforeOff;

  /// Counts the changes that are the skin's own, so listeners look again.
  final int revision;
}
