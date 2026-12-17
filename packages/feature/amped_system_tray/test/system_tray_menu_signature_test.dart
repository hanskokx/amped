import "dart:typed_data";

import "package:amped_system_tray/src/hosts/system_tray_menu.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  String sign(List<NativeMenuItem> items) =>
      SystemTrayMenu.menuSignature(items);

  test("a live label changing does not change the signature", () {
    expect(
      sign([const NativeMenuItem(label: "0:10", live: true)]),
      sign([const NativeMenuItem(label: "0:11", live: true)]),
    );
  });

  test("a changed label or picture does", () {
    final base = sign([const NativeMenuItem(label: "Play")]);
    expect(sign([const NativeMenuItem(label: "Pause")]), isNot(base));
    final cover = Uint8List.fromList([1]);
    expect(
      sign([NativeMenuItem(label: "Play", icon: cover)]),
      isNot(base),
    );
    expect(
      sign([NativeMenuItem(label: "Play", icon: cover)]),
      sign([NativeMenuItem(label: "Play", icon: cover)]),
    );
  });

  test("submenu entries count", () {
    expect(
      sign([
        const NativeMenuItem(
          label: "Skins",
          children: [NativeMenuItem(label: "A")],
        ),
      ]),
      isNot(
        sign([
          const NativeMenuItem(
            label: "Skins",
            children: [NativeMenuItem(label: "B")],
          ),
        ]),
      ),
    );
  });

  NativeMenuItem card({
    String title = "Song",
    bool playing = true,
    int elapsed = 1,
    Uint8List? artwork,
    bool showProgress = true,
  }) => NativeMenuItem.card(
    NativePlayerCard(
      title: title,
      artwork: artwork,
      showProgress: showProgress,
      playing: playing,
      shuffle: false,
      repeatMode: 0,
      hasTracks: true,
      elapsedSec: elapsed,
      onPrevious: () {},
      onTogglePlay: () {},
      onNext: () {},
      onShuffle: () {},
      onRepeat: () {},
    ),
  );

  test("a card's text and progress update in place", () {
    expect(
      sign([card(title: "A", playing: true, elapsed: 1)]),
      sign([card(title: "B", playing: false, elapsed: 99)]),
    );
  });

  test("a card's cover or shape rebuilds the menu", () {
    final base = sign([card()]);
    expect(
      sign([
        card(artwork: Uint8List.fromList([1])),
      ]),
      isNot(base),
    );
    expect(sign([card(showProgress: false)]), isNot(base));
  });
}
