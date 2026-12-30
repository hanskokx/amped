import "dart:async";
import "dart:typed_data";

import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:dart_mappable/dart_mappable.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../api/notifications_api.dart";
import "../contracts/notifications_host.dart";
import "../enums/episode_click_action.dart";
import "../enums/notification_position.dart";
import "../enums/skin_notifier_mode.dart";
import "../enums/skin_notifier_option.dart";

part "notifications_bloc.mapper.dart";
part "notifications_event.dart";
part "notifications_state.dart";

/// The popup (or the operating system's notification, or a modern skin's own
/// notifier) shown when playback moves to another item, and the settings
/// that go with it. It lives as long as the app.
class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {
  NotificationsBloc({
    required this.host,
    required this.api,
    required KeyValueStore store,
    this.popupDuration = const Duration(seconds: 5),
    this.slide = const Duration(milliseconds: 250),
  }) : _store = store,
       super(
         NotificationsState(
           enabledSetting: store.getBool(_enabledKey) ?? true,
           native: store.getBool(_nativeKey) ?? false,
           position: NotificationPosition.fromName(
             store.getString(_positionKey),
           ),
           episodeClick: EpisodeClickAction.fromName(
             store.getString(_episodeClickKey),
           ),
           newEpisodeNotificationsEnabled:
               store.getBool(_newEpisodeNotificationsEnabledKey) ?? true,
         ),
       ) {
    api.listenForClicks((locations) => add(NotificationsClicked(locations)));
    on<NotificationsStarted>(_onStarted);
    on<NotificationsEnabledChanged>(_onEnabledChanged);
    on<NotificationsNativeChanged>(_onNativeChanged);
    on<NotificationsPositionChanged>(_onPositionChanged);
    on<NotificationsEpisodeClickChanged>(_onEpisodeClickChanged);
    on<NotificationsNewEpisodesChanged>(_onNewEpisodesChanged);
    on<NotificationsPlaybackChanged>(_onPlaybackChanged);
    on<NotificationsHidden>((event, emit) => emit(_hidden()));
    on<NotificationsSkinModePicked>(_onSkinModePicked);
    on<NotificationsSkinModeChosen>(_onSkinModeChosen);
    on<NotificationsSkinOptionChosen>(_onSkinOptionChosen);
    on<NotificationsAnnounced>(_onAnnounced);
    on<NotificationsClicked>(_onClicked);
    on<NotificationsPopupExpired>(_onPopupExpired);
    on<NotificationsPopupGone>(_onPopupGone);
  }

  static const _enabledKey = "amped.notifications_enabled";
  static const _nativeKey = "amped.native_notifications";
  static const _positionKey = "amped.notification_position";
  static const _episodeClickKey = "amped.episode_click_action";
  static const _newEpisodeNotificationsEnabledKey =
      "amped.new_episode_notifications_enabled";

  /// What the notifications need from the player, the sources and the skin.
  final NotificationsHost host;
  final NotificationsApi api;

  /// How long Amped's own notification stays up.
  final Duration popupDuration;

  /// How long the popup takes to slide in and out.
  final Duration slide;

  final KeyValueStore _store;
  Timer? _timer;
  Object? _notifiedItem;
  bool _wasPlaying = false;

  /// Whether track changes pop up a notification (any skin; a modern skin's
  /// own notifier when it has one, else a notification in the classic
  /// skin's colors).
  ///
  /// With a modern skin's own notifier this follows the skin's option: its
  /// "Never show" is the same as off.
  bool get enabled =>
      state.enabledSetting &&
      (!skinHasNotifier || skinNotifierMode != SkinNotifierMode.never);

  /// Whether a modern skin's own notifier (and so its options) stands in
  /// for Amped's popup.
  bool get skinHasNotifier =>
      !host.ownsNotifier &&
      (host.skinNotifier?.hasOption(SkinNotifierMode.always.option) ?? false);

  /// The "when to show" option the skin's notifier is on, or null when the
  /// skin has none.
  SkinNotifierMode? get skinNotifierMode {
    final skin = host.skinNotifier;
    if (skin == null) return null;
    for (final mode in SkinNotifierMode.values) {
      if (skin.option(mode.option) == "1") return mode;
    }
    return null;
  }

  /// A modern skin's notifier option such as `Disable in fullscreen`, or
  /// null when the skin has none.
  String? skinNotifierOption(String name) => host.skinNotifier?.option(name);

  /// What a skin's scripts can change of its notifier, its times aside:
  /// whether there is one, whether notifications are on, and the options the
  /// preferences show.
  String get skinNotifierSettings => [
    skinHasNotifier,
    state.enabledSetting,
    for (final mode in SkinNotifierMode.values) skinNotifierOption(mode.option),
    skinNotifierOption(SkinNotifierOption.fullscreen.option),
    skinNotifierOption(SkinNotifierOption.artwork.option),
  ].join("\n");

  /// How long the skin's notifier takes to fade in, stay and fade out.
  String get skinNotifierTimes => [
    skinNotifierOption(SkinNotifierOption.fadeIn.option),
    skinNotifierOption(SkinNotifierOption.hold.option),
    skinNotifierOption(SkinNotifierOption.fadeOut.option),
  ].join("\n");

  /// Whether the notifier window shows: the popup while it is up, or the
  /// skin's notifier while its scripts have it showing ([skinShown]).
  bool windowShows({required bool skinShown}) =>
      enabled && !state.native && (host.ownsNotifier ? state.shown : skinShown);

  Future<void> _onStarted(
    NotificationsStarted event,
    Emitter<NotificationsState> emit,
  ) async {
    if (enabled && state.native) await api.requestPermission();
  }

  Future<void> _onEnabledChanged(
    NotificationsEnabledChanged event,
    Emitter<NotificationsState> emit,
  ) async {
    final enabled = event.enabled ?? !this.enabled;
    // Compared with what shows, not the saved setting: a skin's "Never show"
    // reads as off while that setting is still on.
    if (enabled == this.enabled) return;
    var next = state.copyWith(enabledSetting: enabled);
    if (skinHasNotifier) {
      // The skin's option is the switch: off is "Never show", on brings
      // back what it was on.
      final mode = skinNotifierMode;
      if (!enabled) {
        if (mode != null && mode != SkinNotifierMode.never) {
          next = next.copyWith(modeBeforeOff: mode);
        }
        host.skinNotifier?.setOption(SkinNotifierMode.never.option, "1");
      } else if (mode == SkinNotifierMode.never) {
        host.skinNotifier?.setOption(next.modeBeforeOff.option, "1");
      }
    }
    if (!next.enabledSetting) next = _hide(next);
    await _store.setBool(_enabledKey, next.enabledSetting);
    emit(next.copyWith(revision: next.revision + 1));
  }

  Future<void> _onNativeChanged(
    NotificationsNativeChanged event,
    Emitter<NotificationsState> emit,
  ) async {
    final native = event.enabled ?? !state.native;
    if (native == state.native) return;
    if (native) unawaited(api.requestPermission());
    await _store.setBool(_nativeKey, native);
    emit(_hide(state.copyWith(native: native)));
  }

  Future<void> _onPositionChanged(
    NotificationsPositionChanged event,
    Emitter<NotificationsState> emit,
  ) async {
    if (event.position == state.position) return;
    await _store.setString(_positionKey, event.position.name);
    emit(state.copyWith(position: event.position));
  }

  Future<void> _onEpisodeClickChanged(
    NotificationsEpisodeClickChanged event,
    Emitter<NotificationsState> emit,
  ) async {
    if (event.action == state.episodeClick) return;
    await _store.setString(_episodeClickKey, event.action.name);
    emit(state.copyWith(episodeClick: event.action));
  }

  Future<void> _onNewEpisodesChanged(
    NotificationsNewEpisodesChanged event,
    Emitter<NotificationsState> emit,
  ) async {
    if (event.enabled == state.newEpisodeNotificationsEnabled) return;
    await _store.setBool(_newEpisodeNotificationsEnabledKey, event.enabled);
    emit(state.copyWith(newEpisodeNotificationsEnabled: event.enabled));
  }

  /// Pops the notification up when playback moves to another item.
  void _onPlaybackChanged(
    NotificationsPlaybackChanged event,
    Emitter<NotificationsState> emit,
  ) {
    final item = event.item;
    final playing = event.playing;
    final changed = item != null && !identical(item, _notifiedItem);
    if (playing && (changed || !_wasPlaying) && item != null) {
      if (enabled && state.native && (changed || _notifiedItem == null)) {
        unawaited(_postNative(item));
      } else if (changed || _notifiedItem == null) {
        emit(_showPopup());
      }
    }
    if (playing) _notifiedItem = item;
    _wasPlaying = playing;
  }

  Future<void> _postNative(Object item) async {
    final notice = await host.noticeFor(item);
    await api.show(
      title: notice.title,
      body: notice.body,
      artwork: notice.artwork,
    );
  }

  /// A modern skin's notifier option set to "never" off and back on.
  Future<void> _onSkinModePicked(
    NotificationsSkinModePicked event,
    Emitter<NotificationsState> emit,
  ) async {
    if (!skinHasNotifier) return;
    final mode = skinNotifierMode;
    var next = state;
    if (mode != null && mode != SkinNotifierMode.never) {
      next = next.copyWith(modeBeforeOff: mode);
      if (!next.enabledSetting) {
        next = next.copyWith(enabledSetting: true);
        await _store.setBool(_enabledKey, true);
      }
    }
    emit(next.copyWith(revision: next.revision + 1));
  }

  void _onSkinModeChosen(
    NotificationsSkinModeChosen event,
    Emitter<NotificationsState> emit,
  ) {
    host.skinNotifier?.setOption(event.mode.option, "1");
    emit(state.copyWith(revision: state.revision + 1));
  }

  void _onSkinOptionChosen(
    NotificationsSkinOptionChosen event,
    Emitter<NotificationsState> emit,
  ) {
    host.skinNotifier?.setOption(event.name, event.value);
    emit(state.copyWith(revision: state.revision + 1));
  }

  /// Tells the user of something that happened in the background, in a
  /// notification of the system; nothing when notifications are off.
  Future<void> _onAnnounced(
    NotificationsAnnounced event,
    Emitter<NotificationsState> emit,
  ) async {
    if (!enabled ||
        (event.episodes.isNotEmpty && !state.newEpisodeNotificationsEnabled)) {
      return;
    }
    await api.requestPermission();
    await api.show(
      title: event.title,
      body: event.body,
      artwork: event.artwork,
      locations: event.episodes,
    );
  }

  /// The user clicked a notification of the new episodes at [locations]:
  /// does what [NotificationsState.episodeClick] says.
  Future<void> _onClicked(
    NotificationsClicked event,
    Emitter<NotificationsState> emit,
  ) async {
    final action = state.episodeClick;
    if (event.locations.isEmpty || action == EpisodeClickAction.nothing) return;
    await host.openItems(
      event.locations,
      play: action == EpisodeClickAction.play,
    );
  }

  /// Slides Amped's popup in for a few seconds.
  NotificationsState _showPopup() {
    _timer?.cancel();
    _timer = Timer(popupDuration, () => add(const NotificationsPopupExpired()));
    return state.copyWith(shown: true, revealed: true);
  }

  void _onPopupExpired(
    NotificationsPopupExpired event,
    Emitter<NotificationsState> emit,
  ) {
    // Slide away first, then hide the window.
    _timer = Timer(slide, () => add(const NotificationsPopupGone()));
    emit(state.copyWith(revealed: false));
  }

  void _onPopupGone(
    NotificationsPopupGone event,
    Emitter<NotificationsState> emit,
  ) {
    _timer = null;
    emit(state.copyWith(shown: false));
  }

  NotificationsState _hidden() => _hide(state);

  NotificationsState _hide(NotificationsState from) {
    _timer?.cancel();
    _timer = null;
    return from.copyWith(shown: false, revealed: false);
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    await api.dispose();
    return super.close();
  }
}
