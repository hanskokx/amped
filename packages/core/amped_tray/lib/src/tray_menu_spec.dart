import "dart:convert";
import "dart:ui" show VoidCallback;

import "package:flutter/foundation.dart" show visibleForTesting;

import "package:window_dock/window_dock.dart";

/// The description of [items] that crosses to the native side, as a list of
/// plain maps.
///
/// Every item that opens no submenu gets an id, counted up from 1 in the
/// order the items are listed, and its callback is put in [callbacks] under
/// it. The same list always yields the same ids, so a menu updated in place
/// keeps the ids it was built with. Pictures are left out unless
/// [withPictures]: updates never touch them.
List<Map<String, Object?>> encodeTrayMenu(
  List<NativeMenuItem> items,
  Map<int, VoidCallback> callbacks, {
  bool withPictures = true,
}) {
  var lastId = 0;
  int nextId() => ++lastId;
  List<Map<String, Object?>> encode(List<NativeMenuItem> level) => [
    for (final item in level)
      if (item.separator)
        {"separator": true}
      else if (item.card != null)
        {"card": encodeCard(item.card!, callbacks, nextId, withPictures)}
      else
        {
          "label": item.label,
          "enabled":
              item.enabled &&
              (item.onSelected != null || item.children.isNotEmpty),
          "checked": item.checked,
          if (item.mixed && !item.checked) "mixed": true,
          if (withPictures && item.icon != null)
            "icon": base64Encode(item.icon!),
          if (withPictures && item.symbol != null) "symbol": item.symbol,
          if (item.children.isNotEmpty)
            "items": encode(item.children)
          else
            "id": () {
              final id = nextId();
              final onSelected = item.onSelected;
              if (onSelected != null) callbacks[id] = onSelected;
              return id;
            }(),
        },
  ];
  return encode(items);
}

/// The description of a now-playing [card]. Its four buttons get ids from
/// [nextId], in the order previous, play or pause, next, shuffle, repeat, and their
/// callbacks go in [callbacks].
@visibleForTesting
Map<String, Object?> encodeCard(
  NativePlayerCard card,
  Map<int, VoidCallback> callbacks,
  int Function() nextId,
  bool withPictures,
) {
  int register(VoidCallback callback) {
    final id = nextId();
    callbacks[id] = callback;
    return id;
  }

  final artwork = card.artwork;
  return {
    "title": card.title,
    "subtitle": card.subtitle,
    if (withPictures && artwork != null) "artwork": base64Encode(artwork),
    "showArtwork": card.showArtwork,
    "showProgress": card.showProgress,
    "playing": card.playing,
    "shuffle": card.shuffle,
    "repeat": card.repeatMode,
    "enabled": card.hasTracks,
    "elapsed": card.elapsedSec,
    "duration": card.durationSec,
    "accent": card.accent,
    "previous": register(card.onPrevious),
    "toggle": register(card.onTogglePlay),
    "next": register(card.onNext),
    "shuffleId": register(card.onShuffle),
    "repeatId": register(card.onRepeat),
  };
}
