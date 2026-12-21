import "dart:async";
import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_maki/src/lsp/json_rpc.dart";
import "package:amped_maki/src/lsp/server.dart";
import "package:test/test.dart";

/// A client for the server over in-memory streams.
class _Client {
  _Client(MakiLanguageServer server) {
    exitCode = server.serve(_input.stream, _output.addAll);
  }

  final _input = StreamController<List<int>>();
  final List<int> _output = [];
  late final Future<int> exitCode;
  int _id = 0;

  void notify(String method, [Map<String, Object?>? params]) => _input.add(
    frameMessage({"jsonrpc": "2.0", "method": method, "params": ?params}),
  );

  /// Sends a request and returns its reply message.
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?>? params,
  ]) async {
    final id = ++_id;
    _input.add(
      frameMessage({
        "jsonrpc": "2.0",
        "id": id,
        "method": method,
        "params": ?params,
      }),
    );
    final all = await messages();
    return all.firstWhere((m) => m["id"] == id);
  }

  Future<List<Map<String, Object?>>> messages() async {
    await Future<void>.delayed(Duration.zero);
    await pumpEventQueue();
    return (await readFrames(
      Stream.value(List.of(_output)),
    ).toList()).cast<Map<String, Object?>>();
  }

  /// The diagnostics last published for [uri].
  Future<List<Map<String, Object?>>> diagnostics(String uri) async {
    final published = (await messages()).where(
      (m) =>
          m["method"] == "textDocument/publishDiagnostics" &&
          (m["params"]! as Map)["uri"] == uri,
    );
    return ((published.last["params"]! as Map)["diagnostics"] as List)
        .cast<Map<String, Object?>>();
  }

  Future<void> initialize() async {
    await request("initialize", {"capabilities": {}});
    notify("initialized", {});
  }

  void open(String uri, String text) => notify("textDocument/didOpen", {
    "textDocument": {
      "uri": uri,
      "languageId": "maki",
      "version": 1,
      "text": text,
    },
  });

  void change(String uri, String text) => notify("textDocument/didChange", {
    "textDocument": {"uri": uri, "version": 2},
    "contentChanges": [
      {"text": text},
    ],
  });

  Map<String, Object?> at(String uri, int line, int character) => {
    "textDocument": {"uri": uri},
    "position": {"line": line, "character": character},
  };

  /// Sends raw bytes, as a misbehaving client would.
  void sendRaw(List<int> bytes) => _input.add(bytes);

  Future<void> close() => _input.close();
}

const _main = """
#include "util.mi"
Global Button Play;

System.onScriptLoaded() {
  Play.hide();
}

Play.onLeftButtonUp(Int x, Int y) {
  Int n = helper();
}
""";

const _util = """
Function Int helper();
Int helper() { return 1; }
""";

void main() {
  late Directory folder;
  late String mainUri;
  late String utilUri;
  late MakiLanguageServer server;
  late _Client client;

  setUp(() {
    folder = Directory.systemTemp.createTempSync("makils_test");
    File("${folder.path}/main.m").writeAsStringSync(_main);
    File("${folder.path}/util.mi").writeAsStringSync(_util);
    mainUri = File("${folder.path}/main.m").uri.toString();
    utilUri = File("${folder.path}/util.mi").uri.toString();
    server = MakiLanguageServer(const MakiFileSources());
    client = _Client(server);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  group("bad input", () {
    test("a frame without a Content-Length is a parse error", () async {
      client.sendRaw("X-Nothing: 1\r\n\r\n".codeUnits);
      final error = (await client.messages()).last["error"]! as Map;
      expect(error["code"], -32700);
    });

    test("a frame that is not an object is an invalid request", () async {
      client.sendRaw(frameMessage([1, 2]));
      final error = (await client.messages()).last["error"]! as Map;
      expect(error["code"], -32600);
    });

    test("a request that throws is answered with an internal error", () async {
      await client.initialize();
      final reply = await client.request("textDocument/hover", {
        "textDocument": 5,
      });
      expect((reply["error"]! as Map)["code"], -32603);
    });
  });

  group("lifecycle", () {
    test("initialize announces what is supported", () async {
      final reply = await client.request("initialize", {"capabilities": {}});
      final capabilities =
          (reply["result"]! as Map)["capabilities"]! as Map<String, Object?>;
      expect(
        capabilities.keys,
        containsAll([
          "textDocumentSync",
          "completionProvider",
          "hoverProvider",
          "definitionProvider",
          "referencesProvider",
          "documentSymbolProvider",
          "documentFormattingProvider",
        ]),
      );
    });

    test("a request before initialize is refused", () async {
      final reply = await client.request("textDocument/hover", {});
      expect((reply["error"]! as Map)["code"], -32002);
    });

    test(
      "an unknown request is answered, an unknown notification not",
      () async {
        await client.initialize();
        client.notify("workspace/somethingNew");
        final reply = await client.request("workspace/somethingElse");
        expect((reply["error"]! as Map)["code"], -32601);
      },
    );

    test("shutdown then exit ends with 0", () async {
      await client.initialize();
      final reply = await client.request("shutdown");
      expect(reply["result"], isNull);
      expect(reply.containsKey("error"), isFalse);
      client.notify("exit");
      expect(await client.exitCode, 0);
    });

    test("exit without shutdown ends with 1", () async {
      await client.initialize();
      client.notify("exit");
      expect(await client.exitCode, 1);
    });

    test("a request after shutdown is refused", () async {
      await client.initialize();
      await client.request("shutdown");
      final reply = await client.request("textDocument/hover", {});
      expect((reply["error"]! as Map)["code"], -32600);
    });

    test("the end of the input ends with 1", () async {
      await client.initialize();
      await client.close();
      expect(await client.exitCode, 1);
    });
  });

  group("diagnostics", () {
    setUp(() => client.initialize());

    test("a clean script publishes none", () async {
      client.open(mainUri, _main);
      expect(await client.diagnostics(mainUri), isEmpty);
    });

    test(
      "an error is published with its range, and clears when fixed",
      () async {
        client.open(mainUri, _main.replaceFirst("Play.hide()", "Play.hide("));
        final found = await client.diagnostics(mainUri);
        expect(found, isNotEmpty);
        expect(found.first["severity"], 1);
        expect(found.first["source"], "makils");
        expect((found.first["range"]! as Map)["start"], isA<Map>());
        client.change(mainUri, _main);
        expect(await client.diagnostics(mainUri), isEmpty);
      },
    );

    test("an open include's buffer wins over the file on disk", () async {
      client.open(mainUri, _main);
      client.open(utilUri, "Function Int helper(");
      expect(await client.diagnostics(mainUri), isNotEmpty);
      client.change(utilUri, _util);
      expect(await client.diagnostics(mainUri), isEmpty);
    });

    test("closing a document clears its diagnostics", () async {
      client.open(mainUri, "garbage garbage");
      expect(await client.diagnostics(mainUri), isNotEmpty);
      client.notify("textDocument/didClose", {
        "textDocument": {"uri": mainUri},
      });
      expect(await client.diagnostics(mainUri), isEmpty);
    });

    test("includes are found through the include folders", () async {
      final headers = Directory("${folder.path}/headers")..createSync();
      File(
        "${headers.path}/extra.mi",
      ).writeAsStringSync("Function Int more();");
      final other = _Client(
        MakiLanguageServer(
          const MakiFileSources(),
          includeFolders: [headers.path],
        ),
      );
      await other.initialize();
      other.open(mainUri, '#include "extra.mi"\n$_main');
      expect(await other.diagnostics(mainUri), isEmpty);
      // Without the folder the include is not found.
      client.open(mainUri, '#include "extra.mi"\n$_main');
      expect(await client.diagnostics(mainUri), isNotEmpty);
    });
  });

  group("language features", () {
    setUp(() async {
      await client.initialize();
      client.open(mainUri, _main);
    });

    test("completion after a dot offers members", () async {
      final text = _main.replaceFirst("Play.hide();", "Play.");
      client.change(mainUri, text);
      final line = text.split("\n").indexWhere((l) => l.contains("  Play."));
      final reply = await client.request(
        "textDocument/completion",
        client.at(mainUri, line, 7),
      );
      final items = ((reply["result"]! as Map)["items"]! as List).cast<Map>();
      expect(items.map((i) => i["label"]), contains("hide"));
      expect(items.first["kind"], isA<int>());
    });

    test("hover says what a name is", () async {
      final reply = await client.request(
        "textDocument/hover",
        client.at(mainUri, 1, 15),
      );
      final result = reply["result"]! as Map;
      expect((result["contents"]! as Map)["value"], contains("Play"));
      expect((result["range"]! as Map)["start"], {"line": 1, "character": 14});
    });

    test("hover on nothing is null", () async {
      final reply = await client.request(
        "textDocument/hover",
        client.at(mainUri, 2, 0),
      );
      expect(reply["result"], isNull);
    });

    test("definition finds a global", () async {
      final reply = await client.request(
        "textDocument/definition",
        client.at(mainUri, 4, 3),
      );
      final result = reply["result"]! as Map;
      expect(result["uri"], mainUri);
      expect((result["range"]! as Map)["start"], {"line": 1, "character": 14});
    });

    test("definition crosses into an include", () async {
      final line = _main.split("\n").indexWhere((l) => l.contains("helper()"));
      final reply = await client.request(
        "textDocument/definition",
        client.at(mainUri, line, 11),
      );
      expect((reply["result"]! as Map)["uri"], utilUri);
    });

    test("definition on an #include opens the file", () async {
      final reply = await client.request(
        "textDocument/definition",
        client.at(mainUri, 0, 12),
      );
      final result = reply["result"]! as Map;
      expect(result["uri"], utilUri);
      expect((result["range"]! as Map)["start"], {"line": 0, "character": 0});
    });

    test("references list the uses, with or without the declaration", () async {
      Future<List> refs(bool declaration) async {
        final reply = await client.request("textDocument/references", {
          ...client.at(mainUri, 4, 3),
          "context": {"includeDeclaration": declaration},
        });
        return reply["result"]! as List;
      }

      final withDeclaration = await refs(true);
      final without = await refs(false);
      expect(withDeclaration.length, greaterThanOrEqualTo(3));
      expect(without.length, withDeclaration.length - 1);
    });

    test("document symbols are the outline", () async {
      final reply = await client.request("textDocument/documentSymbol", {
        "textDocument": {"uri": mainUri},
      });
      final names = (reply["result"]! as List).map((s) => (s as Map)["name"]);
      expect(names, contains("Play"));
    });

    test("formatting returns one edit, none when already formatted", () async {
      const messy =
          "Global   Button   Play;\nSystem.onScriptLoaded(){\nPlay.hide();}\n";
      client.change(mainUri, messy);
      final reply = await client.request("textDocument/formatting", {
        "textDocument": {"uri": mainUri},
        "options": {"tabSize": 2, "insertSpaces": true},
      });
      final edits = reply["result"]! as List;
      expect(edits, hasLength(1));
      expect((edits.single as Map)["newText"], formatMaki(messy));
      expect(((edits.single as Map)["range"]! as Map)["start"], {
        "line": 0,
        "character": 0,
      });

      client.change(mainUri, formatMaki(messy));
      final again = await client.request("textDocument/formatting", {
        "textDocument": {"uri": mainUri},
        "options": {},
      });
      expect(again["result"], isEmpty);
    });

    test("a request for a document that is not open is null", () async {
      final reply = await client.request(
        "textDocument/hover",
        client.at("file:///nowhere/x.m", 0, 0),
      );
      expect(reply["result"], isNull);
    });
  });
}
