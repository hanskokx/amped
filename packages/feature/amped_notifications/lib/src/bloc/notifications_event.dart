part of "notifications_bloc.dart";

/// What changes the notifications: the user's choices, playback moving on,
/// a skin's own option, a timer.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class NotificationsEvent with NotificationsEventMappable {
  const NotificationsEvent();
}

/// The app started: ask the system's permission when its notifications are on.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsStarted extends NotificationsEvent
    with NotificationsStartedMappable {
  const NotificationsStarted();
}

/// Notifications on or off, from a switch ([enabled]) or a menu item (null: the other way round).
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsEnabledChanged extends NotificationsEvent
    with NotificationsEnabledChangedMappable {
  const NotificationsEnabledChanged([this.enabled]);

  final bool? enabled;
}

/// The system's notification instead of Amped's own, on or off ([enabled]), or the other way round when null.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsNativeChanged extends NotificationsEvent
    with NotificationsNativeChangedMappable {
  const NotificationsNativeChanged([this.enabled]);

  final bool? enabled;
}

/// Where Amped's own notification appears.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsPositionChanged extends NotificationsEvent
    with NotificationsPositionChangedMappable {
  const NotificationsPositionChanged(this.position);

  final NotificationPosition position;
}

/// What clicking the notification of new episodes does.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsEpisodeClickChanged extends NotificationsEvent
    with NotificationsEpisodeClickChangedMappable {
  const NotificationsEpisodeClickChanged(this.action);

  final EpisodeClickAction action;
}

/// Whether newly found podcast episodes are announced.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsNewEpisodesChanged extends NotificationsEvent
    with NotificationsNewEpisodesChangedMappable {
  const NotificationsNewEpisodesChanged(this.enabled);

  final bool enabled;
}

/// Playback moved: [item] is what is current (anything the host knows how to describe), and [playing] whether it plays.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsPlaybackChanged extends NotificationsEvent
    with NotificationsPlaybackChangedMappable {
  const NotificationsPlaybackChanged({
    required this.item,
    required this.playing,
  });

  final Object? item;
  final bool playing;
}

/// Hides the popup (its window closed).
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsHidden extends NotificationsEvent
    with NotificationsHiddenMappable {
  const NotificationsHidden();
}

/// The skin's own "when to show" option was set to something, which turns notifications on here too (or off, with "Never show").
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsSkinModePicked extends NotificationsEvent
    with NotificationsSkinModePickedMappable {
  const NotificationsSkinModePicked();
}

/// The skin's scripts changed only how long its notifier takes, as they do at
/// every step of a drag on those times.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsSkinRetimed extends NotificationsSkinModePicked
    with NotificationsSkinRetimedMappable
    implements ContinuousEvent {
  const NotificationsSkinRetimed();
}

/// Preferences chose when the skin's notifier shows.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsSkinModeChosen extends NotificationsEvent
    with NotificationsSkinModeChosenMappable {
  const NotificationsSkinModeChosen(this.mode);

  final SkinNotifierMode mode;
}

/// Preferences set another of the skin's notifier options.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsSkinOptionChosen extends NotificationsEvent
    with NotificationsSkinOptionChosenMappable {
  const NotificationsSkinOptionChosen(this.name, this.value);

  final String name;
  final String value;
}

/// A value a drag in Preferences passes through, which the skin gets at once.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsSkinOptionDragged extends NotificationsSkinOptionChosen
    with NotificationsSkinOptionDraggedMappable
    implements ContinuousEvent {
  const NotificationsSkinOptionDragged(super.name, super.value);
}

/// Tells the user of something that happened in the background, in a system notification.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsAnnounced extends NotificationsEvent
    with NotificationsAnnouncedMappable {
  const NotificationsAnnounced({
    required this.title,
    required this.body,
    this.artwork,
    this.episodes = const [],
  });

  final String title;
  final String body;
  final Uint8List? artwork;
  final List<String> episodes;
}

/// The user clicked a notification of the new episodes at [locations].
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsClicked extends NotificationsEvent
    with NotificationsClickedMappable {
  const NotificationsClicked(this.locations);

  final List<String> locations;
}

/// The popup's time is up: it slides away.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsPopupExpired extends NotificationsEvent
    with NotificationsPopupExpiredMappable {
  const NotificationsPopupExpired();
}

/// The popup has slid away: its window hides.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class NotificationsPopupGone extends NotificationsEvent
    with NotificationsPopupGoneMappable {
  const NotificationsPopupGone();
}
