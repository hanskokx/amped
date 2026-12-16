import "dart:convert";
import "dart:typed_data";

import "package:amped_tray/amped_tray.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  List<NativeMenuItem> menu({
    void Function()? onPlay,
    void Function()? onQuit,
  }) => [
    NativeMenuItem(
      label: "Song",
      icon: Uint8List.fromList([1, 2, 3]),
      enabled: false,
    ),
    const NativeMenuItem(label: "0:10", live: true, enabled: false),
    const NativeMenuItem.separator(),
    NativeMenuItem(label: "Play", onSelected: onPlay),
    NativeMenuItem(
      label: "Windows",
      children: [
        NativeMenuItem(
          label: "Equalizer",
          checkable: true,
          checked: true,
          onSelected: () {},
        ),
      ],
    ),
    NativeMenuItem(label: "Quit", onSelected: onQuit),
  ];

  test("gives each leaf an id in listing order and collects its callback", () {
    var played = 0;
    final callbacks = <int, void Function()>{};
    final spec = encodeTrayMenu(menu(onPlay: () => played++), callbacks);

    expect(spec[0]["id"], 1);
    expect(spec[1]["id"], 2);
    expect(spec[2], {"separator": true});
    expect(spec[3]["id"], 3);
    expect(spec[4].containsKey("id"), isFalse);
    final windows = (spec[4]["items"]! as List).single as Map;
    expect(windows["id"], 4);
    expect(windows["checked"], isTrue);
    expect(spec[5]["id"], 5);

    // Quit has no callback here, so only Play and Equalizer are collected.
    expect(callbacks.keys, unorderedEquals([3, 4]));
    callbacks[3]!();
    expect(played, 1);
  });

  test("sends pictures as base64 and leaves them out of updates", () {
    final full = encodeTrayMenu(menu(), {});
    expect(full[0]["icon"], base64Encode([1, 2, 3]));

    final update = encodeTrayMenu(menu(), {}, withPictures: false);
    expect(update[0].containsKey("icon"), isFalse);
  });

  test("greys out an item that does nothing", () {
    final spec = encodeTrayMenu(menu(), {});
    expect(spec[3]["enabled"], isFalse); // Play has no callback here
    expect(spec[5]["enabled"], isFalse);
    final withCallbacks = encodeTrayMenu(
      menu(onPlay: () {}, onQuit: () {}),
      {},
    );
    expect(withCallbacks[3]["enabled"], isTrue);
    expect(withCallbacks[5]["enabled"], isTrue);
  });

  test("the same menu yields the same ids every time", () {
    final first = jsonEncode(encodeTrayMenu(menu(), {}, withPictures: false));
    final second = jsonEncode(encodeTrayMenu(menu(), {}, withPictures: false));
    expect(first, second);
  });

  test("a card gets five button ids and carries its cover only in a build", () {
    var shuffled = 0;
    final callbacks = <int, void Function()>{};
    final items = [
      NativeMenuItem.card(
        NativePlayerCard(
          title: "Song",
          subtitle: "Artist",
          artwork: Uint8List.fromList([9]),
          playing: true,
          shuffle: false,
          repeatMode: 0,
          hasTracks: true,
          elapsedSec: 5,
          durationSec: 100,
          onPrevious: () {},
          onTogglePlay: () {},
          onNext: () {},
          onShuffle: () => shuffled++,
          onRepeat: () {},
        ),
      ),
      NativeMenuItem(label: "Quit", onSelected: () {}),
    ];
    final spec = encodeTrayMenu(items, callbacks);
    final card = spec[0]["card"]! as Map;
    expect(card["previous"], 1);
    expect(card["toggle"], 2);
    expect(card["next"], 3);
    expect(card["shuffleId"], 4);
    expect(card["artwork"], base64Encode([9]));
    expect(card["elapsed"], 5);
    expect(card["duration"], 100);
    expect(card["repeatId"], 5);
    expect(spec[1]["id"], 6);
    callbacks[4]!();
    expect(shuffled, 1);

    final update = encodeTrayMenu(items, {}, withPictures: false);
    expect((update[0]["card"]! as Map).containsKey("artwork"), isFalse);
  });
}
