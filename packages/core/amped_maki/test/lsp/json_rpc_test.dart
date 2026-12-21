import "dart:async";
import "dart:convert";

import "package:amped_maki/src/lsp/json_rpc.dart";
import "package:test/test.dart";

void main() {
  test("frames and reads a message", () async {
    final bytes = frameMessage({"a": "é"});
    expect(ascii.decode(bytes.sublist(0, 16)), "Content-Length: ");
    expect(await readFrames(Stream.value(bytes)).toList(), [
      {"a": "é"},
    ]);
  });

  test("reads messages split across chunks and several in one chunk", () async {
    final all = [
      ...frameMessage({"n": 1}),
      ...frameMessage({"n": 2}),
    ];
    final chunks = [
      for (var i = 0; i < all.length; i += 5)
        all.sublist(i, i + 5 > all.length ? all.length : i + 5),
    ];
    expect(await readFrames(Stream.fromIterable(chunks)).toList(), [
      {"n": 1},
      {"n": 2},
    ]);
  });

  test("ignores other headers and the case of the length", () async {
    final body = utf8.encode('{"x":true}');
    final frame = [
      ...ascii.encode(
        "content-length: ${body.length}\r\n"
        "Content-Type: application/vscode-jsonrpc; charset=utf-8\r\n\r\n",
      ),
      ...body,
    ];
    expect(await readFrames(Stream.value(frame)).toList(), [
      {"x": true},
    ]);
  });

  test("reports a bad body and a missing length, then goes on", () async {
    final problems = <String>[];
    final bad = utf8.encode("{nope");
    final input = [
      ...ascii.encode("Content-Length: ${bad.length}\r\n\r\n"),
      ...bad,
      ...ascii.encode("X: y\r\n\r\n"),
      ...frameMessage({"ok": 1}),
    ];
    final frames = await readFrames(
      Stream.value(input),
      onMalformed: problems.add,
    ).toList();
    expect(frames, [
      {"ok": 1},
    ]);
    expect(problems, hasLength(2));
  });
}
