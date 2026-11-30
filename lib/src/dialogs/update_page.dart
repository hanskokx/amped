import "package:amped_l10n/amped_l10n.dart";
import "package:amped_update_checker/amped_update_checker.dart";
import "package:flutter/gestures.dart";
import "package:material_ui/material_ui.dart";

/// Announces [release] with the notes of every version since the running
/// one; [onAnswer] gets true to go to the downloads, false to ignore it.
class UpdatePage extends StatelessWidget {
  const UpdatePage({
    required this.release,
    required this.onAnswer,
    required this.onOpenLink,
    super.key,
  });

  final UpdateInfo? release;
  final ValueChanged<bool> onAnswer;

  /// A web address in the notes was pressed.
  final ValueChanged<Uri> onOpenLink;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            localizations.updateAvailable(release?.version ?? ""),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              // Clear of the scrollbar.
              padding: const EdgeInsets.only(right: 12),
              child: _Notes(
                releases: release?.releases ?? const [],
                onOpenLink: onOpenLink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => onAnswer(false),
                child: Text(localizations.updateIgnore),
              ),
              const SizedBox(width: 8),
              FilledButton(
                autofocus: true,
                onPressed: () => onAnswer(true),
                child: Text(localizations.updateDownload),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The notes of [releases], selectable, with their web addresses as links.
/// Each is headed by its version when there is more than one.
class _Notes extends StatefulWidget {
  const _Notes({required this.releases, required this.onOpenLink});

  final List<ReleaseNotes> releases;
  final ValueChanged<Uri> onOpenLink;

  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  /// A web address, without the punctuation of the sentence around it.
  static final _link = RegExp(
    r"""https?://[^\s<>()\[\]"'*]*[^\s<>()\[\]"'*.,;:!?]""",
  );

  /// The links' tap recognizers, by address.
  final Map<String, TapGestureRecognizer> _taps = {};

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _tap(String address) => _taps.putIfAbsent(
    address,
    () => TapGestureRecognizer()
      ..onTap = () {
        final url = Uri.tryParse(address);
        if (url != null) widget.onOpenLink(url);
      },
  );

  List<InlineSpan> _linked(String text, TextStyle style) {
    final spans = <InlineSpan>[];
    var end = 0;
    for (final match in _link.allMatches(text)) {
      final address = match.group(0)!;
      spans
        ..add(TextSpan(text: text.substring(end, match.start)))
        ..add(
          TextSpan(
            text: address,
            style: style,
            recognizer: _tap(address),
            mouseCursor: SystemMouseCursors.click,
          ),
        );
      end = match.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final link = TextStyle(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.primary,
    );
    final several = widget.releases.length > 1;
    return SelectionArea(
      child: Text.rich(
        TextSpan(
          children: [
            for (final (i, release) in widget.releases.indexed) ...[
              if (i > 0) const TextSpan(text: "\n\n\n"),
              if (several)
                TextSpan(
                  text: "Amped ${release.version}\n\n",
                  style: theme.textTheme.titleMedium,
                ),
              ..._linked(release.notes, link),
            ],
          ],
        ),
      ),
    );
  }
}
