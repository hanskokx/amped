import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// Asks for the name and password of a network share. The ones saved for
/// it come filled in, and the media source it is for, if any, is named.
/// [onAnswer] gets the entered login, or null on Cancel.
class RemoteLoginPage extends StatefulWidget {
  const RemoteLoginPage({
    required this.request,
    required this.onAnswer,
    super.key,
  });

  final RemoteLoginRequest? request;
  final void Function(RemoteLogin? login) onAnswer;

  @override
  State<RemoteLoginPage> createState() => _RemoteLoginPageState();
}

class _RemoteLoginPageState extends State<RemoteLoginPage> {
  late final TextEditingController _user = TextEditingController(
    text: widget.request?.login?.user ?? "",
  );
  late final TextEditingController _password = TextEditingController(
    text: widget.request?.login?.password ?? "",
  );

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_user.text.isEmpty) return;
    widget.onAnswer(RemoteLogin(_user.text, _password.text));
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final request = widget.request;
    final server = request?.server ?? "";
    final source = request?.source;
    final error = request?.error;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    source == null
                        ? localizations.remoteLoginPrompt(server)
                        : localizations.remoteLoginSourcePrompt(source, server),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      localizations.remoteLoginFailed(error),
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  if (request?.sentOpenly ?? false) ...[
                    const SizedBox(height: 8),
                    Text(
                      localizations.shareUnencrypted,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 12),
                  PlatformTextField(
                    controller: _user,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: localizations.remoteLoginUser,
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 8),
                  PlatformTextField(
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: localizations.remoteLoginPassword,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PlatformTextButton(
                onPressed: () => widget.onAnswer(null),
                child: Text(localizations.cancel),
              ),
              const SizedBox(width: 8),
              PlatformFilledButton(
                onPressed: _submit,
                child: Text(localizations.remoteLoginSignIn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
