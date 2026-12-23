import "dart:async";

import "package:amped_library/src/remote/smb1_listing.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";
import "package:smb_connect/smb_connect.dart";
// The package does not export the parts a listing is made of.
// ignore_for_file: implementation_imports
import "package:smb_connect/src/configuration.dart";
import "package:smb_connect/src/connect/common/common_server_message_block_request.dart";
import "package:smb_connect/src/connect/common/common_server_message_block_response.dart";
import "package:smb_connect/src/connect/impl/base_configuration.dart";
import "package:smb_connect/src/connect/impl/smb1/trans/smb_com_transaction.dart";
import "package:smb_connect/src/connect/impl/smb1/trans/smb_com_transaction_response.dart";
import "package:smb_connect/src/connect/smb_transport.dart";
import "package:smb_connect/src/connect/smb_tree.dart";
import "package:smb_connect/src/exceptions.dart" show SmbException;
import "package:smb_connect/src/smb/file_entry.dart";
import "package:smb_connect/src/smb/nt_status.dart";
import "package:smb_connect/src/smb/ntlm_password_authenticator.dart";
import "package:smb_connect/src/smb/request_param.dart";

class _Tree implements SmbTree {
  @override
  void prepare(CommonServerMessageBlockRequest request) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers the requests of the package's own enumerator, one of [answers]
/// each; a request past them is not answered.
class _Transport implements SmbTransport {
  _Transport(this.answers);

  final List<void Function(SmbComTransactionResponse response)> answers;
  int asked = 0;
  int closed = 0;

  /// Whether closing the search fails.
  bool closeFails = false;

  @override
  Duration waitResponseTimeout = const Duration(seconds: 3);

  @override
  final Configuration config = BaseConfiguration(
    credentials: NtlmPasswordAuthenticator(),
    username: "",
    password: "",
    domain: "",
  );

  @override
  Future<SmbComTransactionResponse> sendrecvComTransaction(
    SmbComTransaction request,
    SmbComTransactionResponse response, [
    Set<RequestParam>? params,
  ]) async {
    response.reset();
    if (asked < answers.length) {
      answers[asked](response);
      response
        ..hasMore = false
        ..setReceived();
    }
    asked++;
    return response;
  }

  @override
  Future<T> sendrecv<T extends CommonServerMessageBlockResponse>(
    CommonServerMessageBlockRequest request, {
    CommonServerMessageBlockResponse? response,
    Set<RequestParam>? params,
  }) async {
    closed++;
    if (closeFails) throw SmbException("gone");
    return response! as T;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group("readSmb1Pages", () {
    /// Reads [pages], after which the enumerator keeps saying there is more.
    Future<List<int>> read(
      List<List<int>?> pages, {
      bool endless = false,
      void Function()? onNext,
    }) {
      var at = 0;
      return readSmb1Pages<int>(
        canNext: () => endless || at < pages.length,
        next: () async {
          onNext?.call();
          final page = at < pages.length ? pages[at] : pages.last;
          at++;
          return page;
        },
      );
    }

    test("joins the pages", () async {
      expect(
        await read([
          [1, 2],
          [3],
        ]),
        [1, 2, 3],
      );
    });

    test("an empty folder is empty", () async {
      expect(await read([[]]), isEmpty);
    });

    test("no first page is a failure", () async {
      await expectLater(
        read([null], endless: true),
        throwsA(isA<TimeoutException>()),
      );
    });

    test("an empty answer with nothing after it is a failure", () async {
      var asked = 0;
      await expectLater(
        read([[], null], endless: true, onNext: () => asked++),
        throwsA(isA<TimeoutException>()),
      );
      expect(asked, 2);
    });

    test("a later page that never comes is a failure", () async {
      await expectLater(
        read([
          [1],
          null,
        ], endless: true),
        throwsA(isA<TimeoutException>()),
      );
    });

    test("the same page again is a failure", () async {
      var asked = 0;
      await expectLater(
        read(
          [
            [1, 2],
          ],
          endless: true,
          onNext: () => asked++,
        ),
        throwsA(isA<TimeoutException>()),
      );
      expect(asked, 2);
    });

    test("a later page with nothing on it is the end", () async {
      expect(
        await read([
          [1],
          [],
        ], endless: true),
        [1],
      );
    });
  });

  group("listSmb1Folder", () {
    final folder = SmbFile("/m/", r"\", "m", 0, 0, 0, 0, 0, true);

    Future<List<FileEntry>> list(_Transport transport) =>
        listSmb1Folder(_Tree(), transport, folder);

    void Function(SmbComTransactionResponse) refuses(int status) =>
        (response) => response
          ..errorCode = status
          ..results = [];

    test("a folder closed to the account is forbidden", () async {
      final transport = _Transport([refuses(NtStatus.NT_STATUS_ACCESS_DENIED)]);
      await expectLater(
        list(transport),
        throwsA(
          isA<RemoteAuthException>().having(
            (error) => error.failure.status,
            "status",
            403,
          ),
        ),
      );
      expect(transport.asked, 1);
    });

    test("a folder that is gone is not found", () async {
      await expectLater(
        list(_Transport([refuses(NtStatus.NT_STATUS_OBJECT_PATH_NOT_FOUND)])),
        throwsA(
          isA<SourceException>().having(
            (error) => error.failure.problem,
            "problem",
            SourceProblem.fileNotFound,
          ),
        ),
      );
    });

    test("any other refusal says what it was", () async {
      await expectLater(
        list(_Transport([refuses(NtStatus.NT_STATUS_UNSUCCESSFUL)])),
        throwsA(isA<SmbException>()),
      );
    });

    test("an empty folder that says no file matched is empty", () async {
      final transport = _Transport([refuses(NtStatus.NT_STATUS_NO_SUCH_FILE)]);
      expect(await list(transport), isEmpty);
      expect(transport.asked, 1);
    });

    test("no answer is a failure, and not waited for again", () async {
      final transport = _Transport([]);
      await expectLater(list(transport), throwsA(isA<TimeoutException>()));
      expect(transport.asked, 1);
    });

    test("an answer with nothing in it ends as a failure", () async {
      final transport = _Transport([(response) => response.results = []])
        ..closeFails = true;
      await expectLater(list(transport), throwsA(isA<TimeoutException>()));
      expect(transport.asked, 1, reason: "the second page asks for nothing");
      expect(transport.closed, 1, reason: "the search is closed");
    });
  });
}
