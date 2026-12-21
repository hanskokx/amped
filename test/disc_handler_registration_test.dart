import "dart:io";

import "package:flutter_test/flutter_test.dart";

void main() {
  test("the Linux desktop entry offers Amped for audio CDs", () {
    final entry = File(
      "linux/com.ampedplayer.amped.desktop",
    ).readAsStringSync();
    final mimeTypes = RegExp(
      r"^MimeType=(.*)$",
      multiLine: true,
    ).firstMatch(entry)!.group(1)!.split(";");

    expect(mimeTypes, contains("x-content/audio-cdda"));
    // The desktop passes the disc as an address in %U.
    expect(entry, contains("Exec=amped %U"));
  });

  test("the Windows installer registers an AutoPlay handler for audio CDs", () {
    final script = File("windows/installer/amped.iss").readAsStringSync();

    expect(script, contains("EventHandlers\\PlayCDAudioOnArrival"));
    expect(script, contains("Handlers\\AmpedPlayAudioCD"));
    // The handler starts Amped with the drive as its argument.
    expect(script, contains("Classes\\AmpedPlayAudioCD\\shell\\play\\command"));
    expect(script, contains(r'""{app}\amped.exe"" ""%1"""'));
  });
}
