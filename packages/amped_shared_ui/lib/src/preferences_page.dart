import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// The key of a page of the Preferences dialog: a name, and a const instance
/// for each page a feature contributes. Keys are open, so a feature adds a
/// page by minting a key and registering a [PreferencesPageSpec] for it.
@immutable
final class PreferencesPage {
  const PreferencesPage(this.name);

  final String name;

  @override
  bool operator ==(Object other) =>
      other is PreferencesPage && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => "PreferencesPage($name)";
}

/// What a feature says about its page of the Preferences dialog: its key, its
/// name in the sidebar and how to build it. Where the page sits in the tree is
/// the app's to say, when it registers the spec.
class PreferencesPageSpec {
  const PreferencesPageSpec({
    required this.page,
    required this.title,
    required this.builder,
    this.icon,
  });

  final PreferencesPage page;

  /// The page's name in the sidebar.
  final String Function(AppLocalizations localizations) title;

  /// The picture beside the name in the sidebar, if it has one.
  final IconData? icon;

  /// Builds the page. [active] is whether it is the one showing, for a page
  /// that starts or stops something with it. Called again whenever the dialog
  /// rebuilds, so a builder reads the latest of what it shows.
  final Widget Function(BuildContext context, {required bool active}) builder;
}
