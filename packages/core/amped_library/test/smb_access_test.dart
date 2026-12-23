import "dart:async";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_library/src/remote/smb_access.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";
import "package:smb_connect/smb_connect.dart";
// The package does not export what it throws.
// ignore: implementation_imports
import "package:smb_connect/src/exceptions.dart" show SmbException;

class _File implements SmbFile {
  _File({required this.isExists});

  @override
  final bool isExists;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A connection to a server that has the files in [paths].
class _Connection implements SmbConnect {
  _Connection([this.paths = const {}]);

  final Set<String> paths;

  @override
  Future<SmbFile> file(String path) async =>
      _File(isExists: paths.contains(path));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  RemoteLocation at(String url) => RemoteLocation.tryParse(url)!;

  group("connecting", () {
    late List<(String, String, String, String, bool)> asked;

    setUp(() => asked = []);

    SmbConnector connector([Object? refusal]) =>
        ({
          required host,
          required username,
          required password,
          required domain,
          forceSmb1 = false,
        }) async {
          asked.add((host, domain, username, password, forceSmb1));
          // The package throws strings too.
          // ignore: only_throw_errors
          if (refusal != null) throw refusal;
          return _Connection();
        };

    test("signs in with the location's login", () async {
      await connectToSamba(
        at("smb://nas/Music").withLogin("DOM;ann", "p@ss"),
        connect: connector(),
      );
      expect(asked, [("nas", "DOM", "ann", "p@ss", false)]);
    });

    test("without a login signs in as a guest", () async {
      await connectToSamba(at("smb://nas/Music"), connect: connector());
      expect(asked, [("nas", "", "guest", "", false)]);
    });

    test("speaks SMB 1 only where the location says so", () async {
      await connectToSamba(at("smb://nas/Music?smb=1"), connect: connector());
      expect(asked.single.$5, isTrue);
    });

    test("not reaching the server is no login problem", () async {
      for (final Object error in [
        const SocketException("refused"),
        TimeoutException("no answer"),
        "Can't connect to nas",
      ]) {
        await expectLater(
          connectToSamba(at("smb://nas"), connect: connector(error)),
          throwsA(same(error)),
          reason: "$error",
        );
      }
    });

    test("a refused logon says what the server said", () async {
      for (final (Object error, message) in [
        (SmbException("Logon failure"), "Logon failure"),
        ("No guests", "No guests"),
      ]) {
        await expectLater(
          connectToSamba(at("smb://nas"), connect: connector(error)),
          throwsA(
            isA<RemoteAuthException>().having(
              (refused) => refused.message,
              "message",
              message,
            ),
          ),
        );
      }
    });
  });

  group("a file", () {
    test("that is there is given", () async {
      final file = await existingSmbFile(_Connection({"/s/a.mp3"}), "/s/a.mp3");
      expect(file.isExists, isTrue);
    });

    test("or folder that is not there is not found, by its name", () async {
      Matcher missing(String subject) => throwsA(
        isA<RemoteFileException>()
            .having(
              (error) => error.failure.problem,
              "problem",
              SourceProblem.fileNotFound,
            )
            .having((error) => error.failure.subject, "subject", subject),
      );
      await expectLater(
        existingSmbFile(_Connection(), "/s/a.mp3"),
        missing("/s/a.mp3"),
      );
      // A folder is asked for with a slash at its end.
      await expectLater(
        existingSmbFile(_Connection(), "/s/Gone/", subject: "/s/Gone"),
        missing("/s/Gone"),
      );
    });
  });
}
