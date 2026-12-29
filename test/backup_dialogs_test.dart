import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/app/backup_actions.dart";
import "package:amped/src/app/dialog_requests.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/restore_backup_page.dart";
import "package:amped/src/dialogs/restore_result_page.dart";
import "package:flutter_test/flutter_test.dart";

import "registered_dialogs.dart";

class _Requests implements DialogRequests {
  @override
  ({String details})? restoreBackupRequest = (details: "a.ampcfg");

  @override
  RestoreNotice? restoreNotice = (
    title: "Backup restored",
    kind: NoticeKind.done,
    lines: const ["Sign in again."],
    offersQuit: true,
  );

  final List<String> calls = [];

  @override
  void answerRestoreBackup({required bool restore}) =>
      calls.add("answer $restore");

  @override
  void closeRestoreNotice() => calls.add("close");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Shell implements AmpedShell {
  @override
  final _Requests requests = _Requests();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test("the restore windows show the request and answer it", () {
    final shell = _Shell();
    Object body(AmpedDialog dialog) => specOf(dialog).body(shell, dialog);

    final warning = body(AmpedDialog.restoreBackup) as RestoreBackupPage;
    expect(warning.details, "a.ampcfg");
    warning.onAnswer(true);

    final result = body(AmpedDialog.restoreResult) as RestoreResultPage;
    expect(result.title, "Backup restored");
    expect(result.lines, ["Sign in again."]);
    expect(result.onQuit, isNotNull);
    result.onClose();

    expect(shell.requests.calls, ["answer true", "close"]);
  });
}
