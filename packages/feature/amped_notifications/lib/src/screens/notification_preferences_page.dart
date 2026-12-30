import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/notifications_bloc.dart";
import "../enums/episode_click_action.dart";
import "../enums/notification_position.dart";
import "../enums/skin_notifier_mode.dart";
import "../enums/skin_notifier_option.dart";
import "../generated/notifications_localizations.dart";

/// The Notifications page of the Preferences dialog.
const PreferencesPage notificationsPreferences = PreferencesPage(
  "notifications",
);

/// The Notifications page as the Preferences dialog lists it.
PreferencesPageSpec notificationPreferencesPageSpec({
  required NotificationsBloc notifications,
  required LibrarySourceManager sources,
}) => PreferencesPageSpec(
  page: notificationsPreferences,
  title: (localizations) => lookupNotificationsLocalizations(
    Locale(localizations.localeName.split("_").first),
  ).notifications,
  icon: Icons.notifications_outlined,
  builder: (context, {required active}) => NotificationPreferencesPage(
    notifications: notifications,
    sources: sources,
  ),
);

/// Preferences > General Preferences > Notifications: where Amped's own
/// notification appears.
class NotificationPreferencesPage extends StatelessWidget {
  const NotificationPreferencesPage({
    required this.notifications,
    required this.sources,
    super.key,
  });

  final NotificationsBloc notifications;

  /// The sources, for whether a podcast could bring new episodes.
  final LibrarySourceManager sources;

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [NotificationsLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = AppLocalizations.of(context);
          final l10n = NotificationsLocalizations.of(context);
          final theme = Theme.of(context);
          return ListenableBuilder(
            listenable: sources,
            builder: (context, _) =>
                BlocBuilder<NotificationsBloc, NotificationsState>(
                  bloc: notifications,
                  builder: (context, _) {
                    // The skin's own options (when to show, fades) come first; the
                    // position applies to every in-app notification, the skin's too.
                    final inAppEnabled =
                        notifications.enabled && !notifications.state.native;
                    return PreferencesList(
                      children: [
                        PreferencesPageHeader(
                          icon: Icons.notifications_outlined,
                          text: l10n.notifications,
                          hint: l10n.notificationsPreferencesHint,
                        ),
                        const SizedBox(height: 12),
                        PreferencesGroupView(
                          group: PreferenceGroup(
                            id: "playback",
                            title: localizations.playbackNotifications,
                            icon: Icons.notifications_none,
                            hint: l10n.notificationsEnabledHint,
                            items: [
                              PreferenceToggle(
                                id: "enabled",
                                label: l10n.notificationsShow,
                                icon: Icons.notifications_none,
                                value: notifications.enabled,
                                onChanged: (value) => notifications.add(
                                  NotificationsEnabledChanged(value),
                                ),
                              ),
                              PreferenceToggle(
                                id: "native",
                                label: localizations.nativeNotifications,
                                icon: Icons.desktop_windows_outlined,
                                indented: true,
                                value: notifications.state.native,
                                onChanged: notifications.enabled
                                    ? (value) => notifications.add(
                                        NotificationsNativeChanged(value),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Opacity(
                          opacity: inAppEnabled ? 1 : 0.4,
                          child: IgnorePointer(
                            ignoring: !inAppEnabled,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PrefsHeading(
                                  icon: Icons.chat_bubble_outline,
                                  text: l10n.inAppNotifications,
                                  section: true,
                                ),
                                const SizedBox(height: 8),
                                PlatformCard(
                                  margin: EdgeInsets.zero,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                l10n.notificationPosition,
                                                style:
                                                    theme.textTheme.titleSmall,
                                              ),
                                              Text(
                                                l10n.notificationPositionDisplayed(
                                                  positionLabel(
                                                    l10n,
                                                    notifications
                                                        .state
                                                        .position,
                                                  ),
                                                ),
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        NotificationPositionPicker(
                                          selected:
                                              notifications.state.position,
                                          onSelected: (position) =>
                                              notifications.add(
                                                NotificationsPositionChanged(
                                                  position,
                                                ),
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (sources.hasPodcastSource) ...[
                          const SizedBox(height: 12),
                          _NewEpisodeSettings(
                            notifications: notifications,
                            notificationsEnabled: notifications.enabled,
                          ),
                        ],
                      ],
                    );
                  },
                ),
          );
        },
      ),
    );
  }
}

/// What clicking the notification of newly added episodes does; shown only
/// when a podcast source could bring some.
class _NewEpisodeSettings extends StatelessWidget {
  const _NewEpisodeSettings({
    required this.notifications,
    required this.notificationsEnabled,
  });

  final NotificationsBloc notifications;
  final bool notificationsEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = NotificationsLocalizations.of(context);
    final labels = {
      EpisodeClickAction.nothing: l10n.newEpisodeClickNothing,
      EpisodeClickAction.enqueue: l10n.newEpisodeClickEnqueue,
      EpisodeClickAction.play: l10n.newEpisodeClickPlay,
    };
    final enabled = notifications.state.newEpisodeNotificationsEnabled;
    return PreferencesGroupView(
      group: PreferenceGroup(
        id: "newEpisodes",
        title: l10n.newEpisodeNotifications,
        icon: Icons.podcasts,
        hint: l10n.newEpisodeNotificationsHint,
        items: [
          PreferenceToggle(
            id: "newEpisodes",
            label: l10n.newEpisodeNotificationsToggle,
            value: enabled,
            onChanged: (value) =>
                notifications.add(NotificationsNewEpisodesChanged(value)),
          ),
          PreferenceChoice<EpisodeClickAction>(
            id: "episodeClick",
            label: l10n.newEpisodeClickAction,
            value: notifications.state.episodeClick,
            values: labels.keys.toList(),
            labelOf: (action) => labels[action]!,
            // Nothing to click while the notifications are off.
            onChanged: notificationsEnabled && enabled
                ? (action) => notifications.add(
                    NotificationsEpisodeClickChanged(action),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// The lowercase name of [position] for a sentence.
String positionLabel(
  NotificationsLocalizations l10n,
  NotificationPosition position,
) => switch (position) {
  NotificationPosition.topLeft => l10n.notificationPositionTopLeft,
  NotificationPosition.topCenter => l10n.notificationPositionTopCenter,
  NotificationPosition.topRight => l10n.notificationPositionTopRight,
  NotificationPosition.bottomLeft => l10n.notificationPositionBottomLeft,
  NotificationPosition.bottomCenter => l10n.notificationPositionBottomCenter,
  NotificationPosition.bottomRight => l10n.notificationPositionBottomRight,
};

/// A miniature screen with a pill at each of the six positions; the chosen
/// one is highlighted and checked.
class NotificationPositionPicker extends StatelessWidget {
  const NotificationPositionPicker({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final NotificationPosition selected;
  final ValueChanged<NotificationPosition> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = NotificationsLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 220,
      height: 100,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final top in const [true, false])
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final position in NotificationPosition.values.where(
                  (position) => position.isTop == top,
                ))
                  PlatformTooltip(
                    message: positionLabel(l10n, position),
                    child: GestureDetector(
                      key: ValueKey(position),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelected(position),
                      child: _PositionPill(selected: position == selected),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PositionPill extends StatelessWidget {
  const _PositionPill({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 60,
      height: 24,
      decoration: BoxDecoration(
        color: selected
            ? scheme.primary
            : scheme.onSurface.withValues(alpha: 0.08),
        // An empty place needs an edge to be seen as one to pick.
        border: Border.all(
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: selected
          ? PlatformGlyph(Icons.check, size: 16, color: scheme.onPrimary)
          : null,
    );
  }
}

/// A modern skin's own notifier options, the same ones as its config
/// drawer's Notifications page: when it shows, whether fullscreen and the
/// artwork matter, and how long it fades and stays.
class SkinNotifierOptions extends StatelessWidget {
  const SkinNotifierOptions({required this.notifications, super.key});

  final NotificationsBloc notifications;

  @override
  Widget build(BuildContext context) {
    final l10n = NotificationsLocalizations.of(context);
    final mode = notifications.skinNotifierMode;
    final labels = {
      SkinNotifierMode.always: l10n.notificationShowAlways,
      SkinNotifierMode.windowshade: l10n.notificationShowWindowshade,
      SkinNotifierMode.minimized: l10n.notificationShowMinimized,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PrefsHeading(
          icon: Icons.palette_outlined,
          text: l10n.skinNotifications,
        ),
        const SizedBox(height: 8),
        RadioGroup<SkinNotifierMode>(
          groupValue: mode,
          onChanged: (value) {
            if (value != null)
              notifications.add(NotificationsSkinModeChosen(value));
          },
          child: Column(
            children: [
              for (final entry in labels.entries)
                PlatformRadioListTile<SkinNotifierMode>(
                  dense: true,
                  value: entry.key,
                  title: Text(entry.value),
                ),
            ],
          ),
        ),
        PlatformCheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value:
              notifications.skinNotifierOption(
                SkinNotifierOption.fullscreen.option,
              ) ==
              "1",
          title: Text(l10n.notificationDisableFullscreen),
          onChanged: (value) => notifications.add(
            NotificationsSkinOptionChosen(
              SkinNotifierOption.fullscreen.option,
              value! ? "1" : "0",
            ),
          ),
        ),
        PlatformCheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value:
              notifications.skinNotifierOption(
                SkinNotifierOption.artwork.option,
              ) ==
              "1",
          title: Text(l10n.notificationShowArtwork),
          onChanged: (value) => notifications.add(
            NotificationsSkinOptionChosen(
              SkinNotifierOption.artwork.option,
              value! ? "1" : "0",
            ),
          ),
        ),
        _SkinSeconds(
          notifications: notifications,
          option: SkinNotifierOption.fadeIn.option,
          label: l10n.notificationFadeIn,
        ),
        _SkinSeconds(
          notifications: notifications,
          option: SkinNotifierOption.hold.option,
          label: l10n.notificationHold,
        ),
        _SkinSeconds(
          notifications: notifications,
          option: SkinNotifierOption.fadeOut.option,
          label: l10n.notificationFadeOut,
        ),
      ],
    );
  }
}

/// A skin option holding milliseconds, edited in seconds (0 to 10).
class _SkinSeconds extends StatefulWidget {
  const _SkinSeconds({
    required this.notifications,
    required this.option,
    required this.label,
  });

  final NotificationsBloc notifications;
  final String option;
  final String label;

  @override
  State<_SkinSeconds> createState() => _SkinSecondsState();
}

/// Holds the seconds being dragged to: the skin gets them when the drag ends.
class _SkinSecondsState extends State<_SkinSeconds> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final l10n = NotificationsLocalizations.of(context);
    final millis =
        int.tryParse(
          widget.notifications.skinNotifierOption(widget.option) ?? "",
        ) ??
        0;
    final seconds = _dragged ?? (millis / 1000).clamp(0, 10).toDouble();
    return Row(
      children: [
        SizedBox(width: 120, child: Text(widget.label)),
        Expanded(
          child: PlatformSlider(
            value: seconds,
            max: 10,
            divisions: 40,
            onChanged: (value) => setState(() => _dragged = value),
            onChangeEnd: (value) {
              widget.notifications.add(
                NotificationsSkinOptionChosen(
                  widget.option,
                  "${(value * 1000).round()}",
                ),
              );
              setState(() => _dragged = null);
            },
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            l10n.notificationSeconds(seconds.toStringAsFixed(1)),
          ),
        ),
      ],
    );
  }
}
