import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../generated/library_browser_localizations.dart";
import "../screens/library_view_touch.dart";

/// What the library shows in place of a [source] that has no tracks to list:
/// that it is unavailable and is being tried again, that it wants a login, or
/// only that it can't be browsed.
class FailedSource extends StatelessWidget {
  const FailedSource({
    required this.source,
    required this.colors,
    required this.localizations,
    this.onRetry,
    this.onFix,
    super.key,
  });

  final LibrarySource? source;
  final PlEditConfig colors;
  final AppLocalizations localizations;

  /// Tries the source again; done once it is known what came of it.
  final Future<void> Function(String sourceId)? onRetry;

  /// Opens the source's settings.
  final void Function(String sourceId)? onFix;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final source = this.source;
    final error = source?.error;
    final fix = onFix;
    final offline = source != null && error != null && !source.needsLogin;
    // A small window scrolls to the buttons.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: offline
            ? _Offline(
                key: ValueKey(source.id),
                source: source,
                reason: error.describe(localizations),
                colors: colors,
                onRetry: onRetry,
                onFix: onFix,
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  if (source != null && source.needsLogin) ...[
                    Text(
                      l10n.mlSourceSignInLapsed,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.current,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ] else
                    Text(
                      error?.describe(localizations) ??
                          l10n.mlSourceUnavailable,
                      textAlign: TextAlign.center,
                    ),
                  if (source != null && error != null && fix != null)
                    OutlinedIconButton(
                      colors: colors,
                      icon: Icons.login,
                      label: l10n.mlSourceSignInAgain,
                      semantics: l10n.mlSourceSignInAgain,
                      onTap: () => fix(source.id),
                    ),
                ],
              ),
      ),
    );
  }
}

/// A [source] that could not be read and is tried again by itself.
class _Offline extends StatefulWidget {
  const _Offline({
    required this.source,
    required this.reason,
    required this.colors,
    required this.onRetry,
    required this.onFix,
    super.key,
  });

  final LibrarySource source;
  final String reason;
  final PlEditConfig colors;
  final Future<void> Function(String sourceId)? onRetry;
  final void Function(String sourceId)? onFix;

  @override
  State<_Offline> createState() => _OfflineState();
}

class _OfflineState extends State<_Offline> {
  /// Whether the user's own try is going on. The ones made by itself are not
  /// shown.
  bool _retrying = false;

  Future<void> _retry(Future<void> Function(String sourceId) retry) async {
    setState(() => _retrying = true);
    try {
      await retry(widget.source.id);
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final colors = widget.colors;
    final retry = widget.onRetry;
    final fix = widget.onFix;
    final retryLabel = _retrying
        ? l10n.mlSourceConnecting
        : l10n.skinBrowserRetry;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        RainyCloud(color: colors.normal),
        Text(
          l10n.mlSourceOffline(widget.source.label),
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.current, fontWeight: FontWeight.bold),
        ),
        Text(widget.reason, textAlign: TextAlign.center),
        if (retry != null || fix != null)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (retry != null)
                OutlinedIconButton(
                  colors: colors,
                  active: true,
                  icon: Icons.refresh,
                  label: retryLabel,
                  semantics: retryLabel,
                  onTap: _retrying ? null : () => unawaited(_retry(retry)),
                ),
              if (fix != null)
                OutlinedIconButton(
                  colors: colors,
                  icon: Icons.build_outlined,
                  label: l10n.mlSourceFix,
                  semantics: l10n.mlSourceFix,
                  onTap: () => fix(widget.source.id),
                ),
            ],
          ),
      ],
    );
  }
}

/// A cloud with rain falling from it. It is only a picture: what it stands for
/// is in the text beside it.
class RainyCloud extends StatelessWidget {
  const RainyCloud({required this.color, super.key});

  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 56,
      height: 61,
      child: Stack(
        children: [
          PlatformGlyph(Icons.cloud, size: 56, color: color),
          for (final (left, top) in [(12.0, 48.0), (23.0, 51.0), (34.0, 48.0)])
            Positioned(
              left: left,
              top: top,
              child: PlatformGlyph(Icons.water_drop, size: 10, color: color),
            ),
        ],
      ),
    ),
  );
}
