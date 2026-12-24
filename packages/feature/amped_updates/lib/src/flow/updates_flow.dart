import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";

import "../bloc/updates_bloc.dart";
import "../generated/updates_localizations.dart";
import "../screens/update_screen.dart";

/// The update dialog, the way into the window that announces a release with
/// its notes and offers to install it. The host owns [bloc], which lives as
/// long as the app, and decides what closing the window means and how a web
/// address in the notes opens.
class UpdatesFlow extends StatelessWidget {
  const UpdatesFlow({
    required this.bloc,
    required this.onClose,
    required this.onOpenLink,
    this.offersCoffee = true,
    super.key,
  });

  final UpdatesBloc bloc;

  /// Whether the screen has a Buy Me a Coffee button.
  final bool offersCoffee;

  /// The window has done its work.
  final VoidCallback onClose;

  /// A web address in the notes was pressed.
  final ValueChanged<Uri> onOpenLink;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [UpdatesLocalizations.delegate],
    child: Builder(
      builder: (context) => BlocProvider.value(
        value: bloc,
        child: UpdateScreen(
          onClose: onClose,
          onOpenLink: onOpenLink,
          offersCoffee: offersCoffee,
        ),
      ),
    ),
  );
}
