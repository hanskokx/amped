import "dart:convert";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  /// Checks each input against what a new redactor makes of it.
  void check(Map<String, String> cases) {
    for (final MapEntry(key: input, value: expected) in cases.entries) {
      test(input, () => expect(ReportRedactor().text(input), expected));
    }
  }

  group("text", () {
    const cases = {
      "Cannot open file, path = '/Users/ann/My Music/Séance.flac' (OS Error)":
          "Cannot open file, path = '<path>' (OS Error)",
      r"open C:\Users\Ann\Music\a b.mp3": "open <path>",
      r"open \\nas\share\a.mp3": "open <path>",
      "GET http://192.168.1.5:32400/library?token=abc": "GET <url>",
      "SocketException: Failed host lookup: 'nas.local'":
          "SocketException: Failed host lookup: '<host>'",
      "connect to 10.0.0.7:445 refused": "connect to <host> refused",
      "could not decode Holiday.flac": "could not decode <file 1>.flac",
      "#0 MobileShell.save (package:amped/src/mobile/mobile_shell.dart:12)":
          "#0 MobileShell.save (package:amped/src/mobile/mobile_shell.dart:12)",
    };
    check(cases);
  });

  group("Dart exceptions", () {
    const osError = "(OS Error: No such file or directory, errno = 2)";
    const refused = "(OS Error: Connection refused, errno = 61)";
    const cases = {
      "PathNotFoundException: Cannot open file, path = "
              "'/Users/ann/Rock 'n' Roll, (Live)/Séance.flac' $osError":
          "PathNotFoundException: Cannot open file, path = '<path>' $osError",
      "PathNotFoundException: Cannot rename file to '/tmp/x/y b', "
              "path = '/tmp/nope a' $osError":
          "PathNotFoundException: Cannot rename file to '<path>', "
          "path = '<path>' $osError",
      "FileSystemException: Cannot open, path = 'Ann's demo'":
          "FileSystemException: Cannot open, path = '<path>'",
      "ProcessException: No such file or directory\n"
              "  Command: /usr/bin/nope -i My Song.flac":
          "ProcessException: No such file or directory\n  Command: <path>",
      "ProcessException: Failed\n  Command: ffmpeg -i Secret":
          "ProcessException: Failed\n  Command: <path>",
      "SocketException: Connection refused $refused, "
              "address = nas, port = 61839":
          "SocketException: Connection refused $refused, "
          "address = <host>, port = 61839",
      "SocketException: Connection refused $refused, "
              "address = ::1, port = 61840":
          "SocketException: Connection refused $refused, "
          "address = <host>, port = 61840",
      "SocketException: Failed host lookup: 'nas' $osError":
          "SocketException: Failed host lookup: '<host>' $osError",
      "HttpException: Connection closed, uri = http://nas:32400/a%20b":
          "HttpException: Connection closed, uri = <url>",
      "ClientException with SocketException: Connection refused $refused, "
              "address = nas.local, port = 5, uri=http://nas.local/x":
          "ClientException with SocketException: Connection refused $refused, "
          "address = <host>, port = 5, uri=<url>",
      "HandshakeException: Handshake error (OS Error: \n"
              "\tCERTIFICATE_VERIFY_FAILED: unable(handshake.cc:393))":
          "HandshakeException: Handshake error (OS Error: \n"
          "\tCERTIFICATE_VERIFY_FAILED: unable(handshake.cc:393))",
    };
    check(cases);

    test("one thrown here", () {
      final folder = Directory.systemTemp.createTempSync("Ann Åse");
      addTearDown(() => folder.deleteSync(recursive: true));
      try {
        File("${folder.path}/Don't, (Stop).flac").openSync();
        fail("opened a missing file");
      } on FileSystemException catch (error) {
        final text = ReportRedactor().text("$error");
        expect(text, contains("path = '<path>' (OS Error"));
        expect(text, isNot(contains("Ann")));
        expect(text, isNot(contains("Stop")));
      }
    });
  });

  group("paths", () {
    const cases = {
      "open /Music/Hello, Goodbye (Live) [2003]/x": "open <path>",
      "open /音楽/曲 名.mp3": "open <path>",
      "open ~/Music/My Song.mp3": "open <path>",
      "open ~ann/Music": "open <path>",
      r"open %APPDATA%\Amped\x": "open <path>",
      r"open \\?\C:\Users\Ann": "open <path>",
      "open C:/Users/Ann B/x": "open <path>",
      "open //nas/My Share": "open <path>",
      "open ../Secret Album/x": "open <path>",
      "open Ann Smith/Secret Album/x": "open <path>",
      "open Ann Smith/": "open <path>",
      "open primary:Music/My Album": "open <path>",
      "open %2FUsers%2Fann": "open <path>",
      'open "/Users/ann/a b" and "/c d"': 'open "<path>"',
      '{"path":"/Users/ann/a, b","x":1}': '{"path":"<path>":1}',
      "open content://media/external/audio/My Song 1": "open <url>",
      "open smb://ann:pw@nas/My Music/x y": "open <url>",
      "open file:///Users/ann/My%20Music": "open <url>",
      "open file:/Users/ann/My Music": "open file:<file 1>",
    };
    check(cases);
  });

  group("hosts", () {
    const cases = {
      "reach fe80::1ff:fe23:4567:890a%en0 now": "reach <host> now",
      "reach [2001:db8::1]:445 now": "reach <host> now",
      "reach ::ffff:10.0.0.7 now": "reach <host> now",
      "reach nas:32400 now": "reach <host> now",
      "reach ann@nas now": "reach <host> now",
      "reach music.example.com now": "reach <host> now",
      "connect to nas refused": "connect to <host> refused",
      "connect to host nas port 80": "connect to host <host> port 80",
      "connect to server nas now": "connect to server <host> now",
      "Hostname nas mismatch": "Hostname <host> mismatch",
      "No route to host nas": "No route to host <host>",
      'could not resolve host "nas"': 'could not resolve host "<host>"',
      "reach fritz.box now": "reach <host> now",
      "reach 192-168-1-5.my.ip now": "reach <host> now",
      "reach my.router now": "reach <host> now",
      "reach 10-0-0-7.abc.plex.direct now": "reach <host> now",
      "reach ann.shop now": "reach <host> now",
    };
    check(cases);
  });

  group("file names", () {
    const cases = {
      "could not decode My Song (Live).flac": "could not decode <file 1>.flac",
      "could not decode 'Rock 'n Roll.flac' now":
          "could not decode '<file 1>.flac' now",
      "could not decode Songs to open doors.MP3":
          "could not decode <file 1>.MP3",
      "could not decode 曲 名.m4a": "could not decode <file 1>.m4a",
      "could not decode a.mp3.flac": "could not decode <file 1>.flac",
      "FormatException: Mix.m3u8": "FormatException: <file 1>.m3u8",
      "The file “Secret Album” couldn’t be opened": //
          "The file “<file 1>” couldn’t be opened",
      "in the folder ‘Secret Album’.": "in the folder ‘<file 1>’.",
      'in the folder "Secret Album".': 'in the folder "<file 1>".',
      "The file “Secret Al": "The file “<file 1>",
      "Failed to load My Skin.wsz and Front Cover.JPG":
          "Failed to load <file 1>.wsz and <file 2>.JPG",
    };
    check(cases);

    test("the same file keeps its number", () {
      final r = ReportRedactor();
      expect(
        r.text("a.mp3 then b.mp3 then a.mp3"),
        "<file 1>.mp3 then <file 2>.mp3 then <file 1>.mp3",
      );
      expect(r.metadata({"file": "/Music/b.mp3"}), {"file": "<file 2>.mp3"});
    });
  });

  group("keyed values in text", () {
    const cases = {
      "playing: false→true, location: none→set, ready: false→true":
          "playing: false→true, location: none→set, ready: false→true",
      "playing: false→true, location: none→Secret Album":
          "playing: false→true, location: <path>",
      "[host: nas, path: Secret, Album]": "[host: <host>, path: <path>",
      "sourcePath=Secret Album": "sourcePath=<path>",
      "file: Secret Album.flac": "file: <file 1>.flac",
      "url: nas": "url: <url>",
      "{title: Secret Song, x: 1}": "{title: <name>",
      "trackTitle=Secret Song": "trackTitle=<name>",
    };
    check(cases);
  });

  group("left as it is", () {
    const lines = [
      "",
      "A Bloc changed state",
      "Took 0:00:12.345678 at 2026-12-30T12:30:45.123",
      "type 'Null' is not a subtype of type 'String' in type cast",
      "Unsupported type audio/flac, 3/4 done, I/O error",
      "HTTP/1.1 404",
      "No implementation found on channel com.ampedplayer/audio)",
      "#1      _rootRunUnary (dart:async/zone.dart:1538:47)",
      "#2      new Foo.<anonymous closure> (package:amped/a.dart:3:5)",
      "#3      State.info (package:amped/a.dart:3:5)",
      "<asynchronous suspension>",
      "package:amped/src/a.dart 12:5  State.info",
      "dart:async/zone.dart 1538:47  _rootRunUnary",
      "at com.amped.MainActivity.onCreate(MainActivity.kt:42)",
      "player.maki:12 failed",
      "Closure: () => void from Function '_save@21392851'",
      "Field _controller@21392851 has not been initialized",
      "Instance of _Foo@1234.",
      "No route to host",
      "the host is down",
    ];
    for (final line in lines) {
      test(line, () => expect(ReportRedactor().text(line), line));
    }

    test("a whole stack trace but for its private frame", () {
      expect(
        ReportRedactor().text(
          "#0      A.b (package:amped/a.dart:3:5)\r\n"
          "#1      main (file:///Users/ann/My App/main.dart:3:5)\r\n"
          "#2      _run (dart:async/zone.dart:8:4)\r\n",
        ),
        "#0      A.b (package:amped/a.dart:3:5)\r\n"
        "#1      main (<url>)\r\n"
        "#2      _run (dart:async/zone.dart:8:4)\r\n",
      );
    });
  });

  group("the source an exception quotes", () {
    const cases = {
      "FormatException: Unexpected end (at character 20)\n"
              "...correct horse, battery\n     ^\nafter":
          "FormatException: Unexpected end (at character 20)\n"
          "<excerpt>\n     ^\nafter",
      "FormatException: Unexpected character (at line 3, character 1)\n"
              "ann horse\n^\n":
          "FormatException: Unexpected character (at line 3, character 1)\n"
          "<excerpt>\n^\n",
      "FormatException: Bad login\nann horse\nbattery\n"
              "#0      A.b (package:amped/a.dart:3:5)":
          "FormatException: Bad login\n<excerpt>\n<excerpt>\n"
          "#0      A.b (package:amped/a.dart:3:5)",
      "Unexpected (at character 1) ann horse":
          "Unexpected (at character 1) <excerpt>",
      "Bad line\nann horse\n  ^": "Bad line\n<excerpt>\n  ^",
    };
    check(cases);

    test("one thrown here, in metadata too", () {
      const login = '{"user":"ann","password":"correct horse, battery"';
      try {
        jsonDecode(login);
        fail("read a damaged login");
      } on FormatException catch (error) {
        for (final text in [
          ReportRedactor().text("$error"),
          "${ReportRedactor().metadata({"error": error})}",
        ]) {
          expect(text, contains("FormatException"));
          expect(text, contains("<excerpt>"));
          expect(text, isNot(contains("ann")));
          expect(text, isNot(contains("horse")));
        }
      }
    });
  });

  group("the values of an SQL statement", () {
    const failed = "SqliteException(5): while executing, database is locked";
    const cases = {
      "TagCacheException: $failed\n"
              "  Causing statement: INSERT INTO playlists (name) VALUES (?), "
              "parameters: Road trip":
          "TagCacheException: $failed\n"
          "  Causing statement: INSERT INTO playlists (name) VALUES (?), "
          "parameters: <values>",
      "$failed\n"
              "  Causing statement: UPDATE playlists SET name = ? WHERE id = ?, "
              "parameters: Road trip, 7":
          "$failed\n"
          "  Causing statement: UPDATE playlists SET name = ? WHERE id = ?, "
          "parameters: <values>",
      "$failed\n"
              "  Causing statement: INSERT INTO bookmark_folders (name, kind) "
              "VALUES (?, ?), parameters: Bedtime, music":
          "$failed\n"
          "  Causing statement: INSERT INTO bookmark_folders (name, kind) "
          "VALUES (?, ?), parameters: <values>",
      "$failed\n"
              "  Causing statement:         INSERT INTO discs (disc_id, edits) "
              "VALUES (?, ?)\n"
              "        ON CONFLICT(disc_id) DO UPDATE SET edits = excluded.edits\n"
              "        , parameters: Wn8eRBtfLDfM0qjYPdxrz.Zjs_U-, {}":
          "$failed\n"
          "  Causing statement:         INSERT INTO discs (disc_id, edits) "
          "VALUES (?, ?)\n"
          "        ON CONFLICT(disc_id) DO UPDATE SET edits = excluded.edits\n"
          "        , parameters: <values>",
      "a, parameters: Road\ntrip\r\nhome": "a, parameters: <values>",
      "a, parameters: \nRoad trip": "a, parameters: <values>",
      "a, parameters: Road\ntrip\n"
              "#0      A.b (package:amped/a.dart:3:5)\n"
              "b, parameters: Bedtime\nmusic":
          "a, parameters: <values>\n"
          "#0      A.b (package:amped/a.dart:3:5)\n"
          "b, parameters: <values>",
      "a, parameters: FormatException: Road\ntrip": "a, parameters: <values>",
    };
    check(cases);

    test("go in metadata too", () {
      expect(
        ReportRedactor().metadata({"error": "a, parameters: Road\ntrip"}),
        {"error": "a, parameters: <values>"},
      );
    });
  });

  group("metadata", () {
    test("credentials go whole, at any depth", () {
      const keys = [
        ...["password", "passwd", "secret", "clientSecret", "token", "auth"],
        ...["accessToken", "X-Plex-Token", "x-emby-token", "api_key"],
        ...["apiKey", "X-Api-Key", "apikey", "Authorization", "Cookie"],
        ...["Set-Cookie", "session_id", "sessionId", "signature", "cookies"],
        ...["refresh_token", "id_token", "authToken", "credentials", "login"],
      ];
      for (final key in keys) {
        expect(
          ReportRedactor().metadata({
            "inner": [
              {key: "correct horse"},
            ],
            key: 1234,
          }),
          {
            "inner": [
              {key: "***"},
            ],
            key: "***",
          },
          reason: key,
        );
      }
    });

    test("keyed values go whole; skin and script stay", () {
      final out = ReportRedactor().metadata({
        "location": "smb://ann:pw@nas/x y.mp3",
        "skin": "Base.wal",
        "script": "player.maki",
      });
      expect(out, {
        "location": "<url>",
        "skin": "Base.wal",
        "script": "player.maki",
      });
    });

    test("every key that names a place goes whole", () {
      expect(
        ReportRedactor().metadata({
          "path": "Secret Album",
          "file": "Secret Album",
          "url": "nas",
          "host": "nas",
          "location": "Secret Album",
          "sourcePath": Directory("Secret Album"),
          "uri": Uri.parse("nas"),
          "paths": ["Secret", "Album"],
        }),
        {
          "path": "<path>",
          "file": "<file 1>",
          "url": "<url>",
          "host": "<host>",
          "location": "<path>",
          "sourcePath": "<path>",
          "uri": "<url>",
          "paths": ["<path>", "<path>"],
        },
      );
    });

    test("every key that names something of the user's goes whole", () {
      const keys = [
        ...["title", "album", "artist", "podcast", "episode", "station"],
        ...["playlist", "disc", "release", "name", "user", "username"],
        ...["device", "source", "preset", "message", "trackTitle", "names"],
      ];
      for (final key in keys) {
        expect(
          ReportRedactor().metadata({key: "Living room"}),
          {key: "<name>"},
          reason: key,
        );
      }
      expect(
        ReportRedactor().metadata({"track": 3, "episodes": 2, "skin": "Base"}),
        {"track": 3, "episodes": 2, "skin": "Base"},
      );
    });

    test("keys that say how the app is doing stay", () {
      const kept = {
        "deviceState": "started",
        "protocol": "dlna",
        "feature": "skins",
        "step": "one",
        "bloc": "SkinBloc",
        "command": "next",
      };
      expect(ReportRedactor().metadata(kept), kept);
    });

    test("nested values, keys and objects are covered", () {
      expect(
        ReportRedactor().metadata({
          "count": 3,
          "path": null,
          "ready": true,
          "changes": "path: Secret Album",
          "inner": {
            "host": "nas",
            "/Users/ann": ["open /Users/ann", 1],
          },
          "error": const FileSystemException("Cannot open", "Secret"),
        }),
        {
          "count": 3,
          "path": null,
          "ready": true,
          "changes": "path: <path>",
          "inner": {
            "host": "<host>",
            "<path>": ["open <path>", 1],
          },
          "error": "FileSystemException: Cannot open, path = '<path>'",
        },
      );
    });

    test("a skin or script keeps its name, not its folder", () {
      expect(
        ReportRedactor().metadata({
          "skin": "/Users/ann/My Skins/Base One.wal",
          "script": "Secret Folder/player.maki",
        }),
        {"skin": "Base One.wal", "script": "player.maki"},
      );
      expect(
        ReportRedactor().metadata({
          "skin": r"Secret Skins\Base\",
          "script": "http://nas/player.maki",
        }),
        {"skin": "Base", "script": "<url>"},
      );
    });
  });

  test("a credential in text goes to the end of its line", () {
    const cases = {
      "{password: correct horse, x: 1}": "{password: ***",
      "Cookie: a=b; c=d": "Cookie: ***",
      "passwd=correct horse": "passwd=***",
    };
    for (final MapEntry(key: input, value: expected) in cases.entries) {
      expect(ReportRedactor().text(input), expected);
    }
  });

  test("credentials are masked too", () {
    expect(ReportRedactor().text("api_key=abc"), isNot(contains("abc")));
  });

  test("a placeholder's own characters in the input stay harmless", () {
    expect(ReportRedactor().text("a \uE000 b"), "a  b");
  });

  test("one very long word does not hold the app up", () {
    final word = "Aa" * 100000;
    expect(ReportRedactor().text(word), word);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test("a long run of spaces takes no noticeable time", () {
    final Stopwatch watch = Stopwatch()..start();
    for (final String line in [
      "#1 ${" " * 40000}",
      "#1 ${" " * 40000}:",
      "package:a/a.dart 1 ${" " * 40000}:",
      "package:a/a.dart 1 a${" " * 40000}:",
    ]) {
      ReportRedactor().text(line);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });
}
