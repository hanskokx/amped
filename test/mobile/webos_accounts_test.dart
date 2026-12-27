import "package:amped/src/mobile/webos_accounts.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:webos_bus/webos_bus.dart";

/// webOS's account service, as far as Amped asks it.
class _Service implements WebOSBus {
  final accounts = <String, Map<String, Object?>>{};
  bool down = false;
  bool hasType = true;
  int _made = 0;

  List<String> get shown => [
    for (final account in accounts.values)
      "${account["alias"]} | ${account["username"]}",
  ];

  @override
  Future<Map<String, Object?>> call(
    String uri, [
    Map<String, Object?> arguments = const {},
  ]) async {
    if (down) return const {"returnValue": false};
    switch (uri.split("/").last) {
      case "createAccount":
        expect(
          arguments["templateId"],
          startsWith("com.example.app.account."),
        );
        // What puts the app under "Use account with".
        expect(arguments["capabilityProviders"], [
          {"capability": "Amped", "id": "com.example.app.use"},
        ]);
        if (accounts.values.any(
          (a) => a["username"] == arguments["username"],
        )) {
          return const {
            "returnValue": false,
            "errorCode": "DUPLICATE_ACCOUNT",
          };
        }
        final id = "account${++_made}";
        accounts[id] = arguments;
        return {
          "returnValue": true,
          "result": {"_id": id},
        };
      case "getAccountInfo":
        final account = accounts[arguments["accountId"]];
        return account == null
            ? const {"returnValue": false}
            : {"returnValue": true, "result": account};
      case "listAccountTemplates":
        return {
          "returnValue": true,
          "results": [
            if (hasType) {"templateId": "com.example.app.account"},
          ],
        };
      case "deleteAccount":
        accounts.remove(arguments["accountId"]);
        return const {"returnValue": true};
    }
    throw StateError(uri);
  }

  @override
  Stream<Map<String, Object?>> subscribe(
    String uri, [
    Map<String, Object?> arguments = const {},
  ]) => const Stream.empty();
}

RemoteSourceConfig _server(
  String id, {
  String name = "Home",
  String server = "https://music.example.com:4533",
  String user = "sam",
  RemoteSourceType type = RemoteSourceType.navidrome,
}) => RemoteSourceConfig(
  id: id,
  type: type,
  name: name,
  server: server,
  user: user,
);

void main() {
  late _Service service;
  late List<RemoteSourceConfig> remotes;
  late Set<String> signedIn;
  late MemoryKeyValueStore store;
  // Who a token signs in as, by source; null for a server that cannot say.
  Map<String, String>? names;

  WebOSAccounts accounts() => WebOSAccounts(
    service,
    appId: "com.example.app",
    store: store,
    remotes: () => remotes,
    hasPassword: (id) async => signedIn.contains(id),
    signOut: (id) async => signedIn.remove(id),
    userName: (remote) async =>
        (names ?? (throw StateError("offline")))[remote.id],
  );

  setUp(() {
    service = _Service();
    remotes = [_server("a")];
    signedIn = {"a"};
    store = MemoryKeyValueStore();
    names = {};
  });

  test("a signed-in server is listed once, by name and user", () async {
    await accounts().sync();
    await accounts().sync();
    expect(service.shown, ["Home | sam@music.example.com"]);
  });

  test("a sign-in by token is listed by its server alone", () async {
    remotes = [
      _server("a", type: RemoteSourceType.plex, user: "token"),
      _server("b", name: "Shows", user: LibrarySourceManager.podcastUser),
      // SoundCloud's is the app's client id.
      _server("c", type: RemoteSourceType.soundcloud, user: "4f1c9a"),
    ];
    signedIn = {"a", "b", "c"};
    await accounts().sync();
    expect(service.shown, [
      "Home | music.example.com",
      "Shows | music.example.com (2)",
      "Home | music.example.com (3)",
    ]);
  });

  test("each service's account is of its own type", () async {
    remotes = [
      _server("a", type: RemoteSourceType.plex),
      _server("b", name: "Books", type: RemoteSourceType.audiobookshelf),
    ];
    signedIn = {"a", "b"};
    await accounts().sync();
    expect(
      [for (final account in service.accounts.values) account["templateId"]],
      [
        "com.example.app.account.plex",
        "com.example.app.account.audiobookshelf",
      ],
    );
  });

  test("a sign-in by token is listed with the user it is for", () async {
    remotes = [_server("a", type: RemoteSourceType.plex, user: "token")];
    names = {"a": "Sam"};
    await accounts().sync();
    expect(service.shown, ["Home | Sam@music.example.com"]);
  });

  test("a name that could not be asked for is asked for again", () async {
    remotes = [_server("a", type: RemoteSourceType.plex, user: "token")];
    names = null;
    await accounts().sync();
    expect(service.shown, ["Home | music.example.com"]);
    final first = service.accounts.keys.single;
    await accounts().sync();
    expect(service.accounts.keys.single, first);
    names = {"a": "Sam"};
    await accounts().sync();
    expect(service.shown, ["Home | Sam@music.example.com"]);
  });

  test("a server with no password is not listed", () async {
    signedIn = {};
    await accounts().sync();
    expect(service.shown, isEmpty);
  });

  test("two sources of one sign-in are both listed", () async {
    remotes = [_server("a"), _server("b", name: "Books")];
    signedIn = {"a", "b"};
    await accounts().sync();
    expect(service.shown, [
      "Home | sam@music.example.com",
      "Books | sam@music.example.com (2)",
    ]);
  });

  test("a renamed or removed server's account follows", () async {
    await accounts().sync();
    remotes = [_server("a", name: "Attic")];
    await accounts().sync();
    expect(service.shown, ["Attic | sam@music.example.com"]);
    remotes = [];
    await accounts().sync();
    expect(service.shown, isEmpty);
  });

  test("an account removed in webOS signs its server out", () async {
    await accounts().sync();
    service.accounts.clear();
    await accounts().forgetRemoved();
    expect(signedIn, isEmpty);
    await accounts().sync();
    expect(service.shown, isEmpty);
    // Signing in again lists it again.
    signedIn = {"a"};
    await accounts().sync();
    expect(service.shown, hasLength(1));
  });

  test("one still being removed counts as removed", () async {
    await accounts().sync();
    service.accounts.values.single["beingDeleted"] = true;
    await accounts().forgetRemoved();
    expect(signedIn, isEmpty);
  });

  test("a service that cannot say signs nothing out", () async {
    await accounts().sync();
    service.down = true;
    await accounts().forgetRemoved();
    service
      ..down = false
      ..hasType = false
      ..accounts.clear();
    await accounts().forgetRemoved();
    expect(signedIn, {"a"});
  });

  test("the list is followed once it is read", () async {
    final changes = ValueNotifier(0);
    remotes = [];
    await accounts().follow(changes, () async => remotes = [_server("a")]);
    await pumpEventQueue();
    expect(service.shown, hasLength(1));
    remotes = [];
    changes.value++;
    await pumpEventQueue();
    expect(service.shown, isEmpty);
  });
}
