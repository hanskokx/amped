import "dart:async";

import "package:amped_lsp/amped_lsp.dart";
import "package:amped_preset/preset_language_server.dart";
import "package:test/test.dart";

const _uri = "file:///p/ring.ampvis";
const _source =
    "amped-preset 1\n"
    "name: Ring\n"
    'slider radius "Size" 1..9 = 5\n'
    "[shape s]\n"
    "points: 4\n"
    "x = min(radius, 2)\n";

void main() {
  // The test closes it.
  final server = PresetLanguageServer();
  final input = StreamController<List<int>>();
  tearDownAll(input.close);
  final output = <int>[];
  var id = 0;

  Future<List<Map<String, Object?>>> messages() async {
    await pumpEventQueue();
    return (await readFrames(
      Stream.value(List.of(output)),
    ).toList()).cast<Map<String, Object?>>();
  }

  void send(String method, Map<String, Object?> params, {bool asked = false}) {
    input.add(
      frameMessage({
        "jsonrpc": "2.0",
        if (asked) "id": ++id,
        "method": method,
        "params": params,
      }),
    );
  }

  Future<Object?> ask(String method, [Map<String, Object?>? params]) async {
    send(method, {
      "textDocument": {"uri": _uri},
      ...?params,
    }, asked: true);
    final asked = id;
    return (await messages()).firstWhere((m) => m["id"] == asked)["result"];
  }

  Future<List<Object?>> diagnostics() async {
    final last = (await messages()).lastWhere(
      (m) => m["method"] == "textDocument/publishDiagnostics",
    );
    return (last["params"]! as Map)["diagnostics"] as List<Object?>;
  }

  Map<String, Object?> at(int line, int character) => {
    "position": {"line": line, "character": character},
  };

  test("serves a preset from opening to closing", () async {
    final done = server.serve(input.stream, output.addAll);
    final initialized = await ask("initialize") as Map?;
    expect((initialized!["serverInfo"] as Map)["name"], "presetls");

    send("textDocument/didOpen", {
      "textDocument": {"uri": _uri, "text": _source},
    });
    expect(await diagnostics(), isEmpty);

    final completion =
        await ask("textDocument/completion", at(5, 6)) as Map<String, Object?>;
    expect(
      (completion["items"]! as List).map((c) => (c as Map)["label"]),
      unorderedEquals(["min", "mid", "mid_rel", "mix"]),
    );
    expect(await ask("textDocument/hover", at(5, 6)), isNotNull);
    expect(await ask("textDocument/hover", at(0, 0)), isNull);
    final signature =
        await ask("textDocument/signatureHelp", at(5, 16))
            as Map<String, Object?>;
    expect(signature["activeParameter"], 1);
    expect(await ask("textDocument/signatureHelp", at(5, 0)), isNull);
    final definition =
        await ask("textDocument/definition", at(5, 9)) as Map<String, Object?>;
    expect(((definition["range"]! as Map)["start"] as Map)["line"], 2);
    expect(await ask("textDocument/definition", at(0, 0)), isNull);
    expect(await ask("textDocument/references", at(5, 9)), hasLength(2));
    expect(
      await ask("textDocument/references", {
        ...at(5, 9),
        "context": {"includeDeclaration": false},
      }),
      hasLength(1),
    );
    expect(await ask("textDocument/documentSymbol"), hasLength(2));
    expect(await ask("textDocument/formatting"), hasLength(1));

    send("textDocument/didChange", {
      "textDocument": {"uri": _uri},
      "contentChanges": [
        {"text": "amped-preset 1\nname: Ring\n[shape s]\nx = nope\n"},
      ],
    });
    final found = await diagnostics();
    expect(found, hasLength(1));
    expect(await ask("textDocument/formatting"), isEmpty);
    await ask("textDocument/unknown");

    send("textDocument/didClose", {
      "textDocument": {"uri": _uri},
    });
    expect(await diagnostics(), isEmpty);
    expect(await ask("textDocument/completion", at(0, 0)), isNull);

    await ask("shutdown");
    send("exit", {});
    expect(await done, 0);
  });
}
