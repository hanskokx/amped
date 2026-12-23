part of "share_setup_bloc.dart";

/// The steps of the setup, in order.
enum SetupStep { server, signIn, folder, finish }

/// What is wrong with the fields themselves, found before anything is tested.
enum ShareInputProblem {
  noHost,
  invalidPort,
  noUser,

  /// The server is not the one the saved password is for.
  passwordNeeded,
  passwordUnreadable,

  /// A Samba server that lists no shares needs one typed.
  noShare,
}

/// The fields of the setup, as typed.
///
/// Its text, and that of what holds it, is written by hand: a generated one
/// would put the password in the logs.
@MappableClass(generateMethods: GenerateMethods.copy | GenerateMethods.equals)
class ShareForm with ShareFormMappable {
  const ShareForm({
    this.host = "",
    this.port = "",
    this.https = true,
    this.smb1Only = false,
    this.guest = true,
    this.user = "",
    this.domain = "",
    this.password = "",
    this.path = const [],
    this.name = "",
    this.kind = FolderKind.mixed,
  });

  /// The server's name. A whole address can be pasted here.
  final String host;

  /// WebDAV's port, or empty for the usual one.
  final String port;

  /// Whether WebDAV is encrypted.
  final bool https;

  /// Whether Samba is spoken in SMB 1 only.
  final bool smb1Only;
  final bool guest;
  final String user;

  /// The Windows domain of [user], for Samba.
  final String domain;

  /// Empty when editing keeps the saved one.
  final String password;

  /// The folder, a name per level below the server.
  final List<String> path;

  /// What the source is called.
  final String name;
  final FolderKind kind;

  /// The name signed in with: `DOMAIN;name`, or empty for a guest.
  String get login {
    if (guest) return "";
    final within = domain.trim();
    return within.isEmpty ? user.trim() : "$within;${user.trim()}";
  }

  /// Nothing typed: a pasted address can carry a password too.
  @override
  String toString() =>
      "ShareForm(https: $https, smb1Only: $smb1Only, guest: $guest, "
      "kind: ${kind.name})";
}

/// Where the setup is, and what its tests found.
@MappableClass(generateMethods: GenerateMethods.copy | GenerateMethods.equals)
class ShareSetupState with ShareSetupStateMappable {
  const ShareSetupState({
    this.step = SetupStep.server,
    this.form = const ShareForm(),
    this.busy = false,
    this.saving = false,
    this.input,
    this.failure,
    this.folders,
    this.playable,
    this.saved = false,
    this.saveError,
  });

  final SetupStep step;
  final ShareForm form;

  /// Whether a test or the save is running.
  final bool busy;

  /// Whether it is the save, or the removal, that is running.
  final bool saving;

  /// What the fields lack for the step to be tested.
  final ShareInputProblem? input;

  /// Why the last test failed.
  final ShareFailure? failure;

  /// The folders in the one being browsed; null when there is no list.
  final List<String>? folders;

  /// Whether the folder has something to play. Null on the finish step when
  /// [busy] is over means it could not be told.
  final bool? playable;

  /// Whether the source was saved: the flow is done.
  final bool saved;

  /// Why saving failed.
  final SourceFailure? saveError;

  @override
  String toString() =>
      "ShareSetupState(${step.name}, $form, busy: $busy, "
      "input: ${input?.name}, failure: ${failure?.problem.name}, "
      "saved: $saved)";
}
