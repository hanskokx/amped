import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_tags/amped_tags.dart";
import "package:material_ui/material_ui.dart";

import "../generated/file_info_localizations.dart";
import "group_box.dart";

const TextStyle _text = TextStyle(fontSize: 12);

/// Narrower than this, the cover and format go under the book.
const double _narrowWidth = 480;

/// What an audiobook's File Info shows in place of the music fields: the book
/// and its description, read only, beside its cover and format.
class AudiobookTab extends StatelessWidget {
  const AudiobookTab({
    required this.book,
    required this.format,
    this.cover,
    super.key,
  });

  final AudiobookInfo book;

  /// The Format Info text.
  final String format;
  final Uint8List? cover;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = FileInfoLocalizations.of(context);
    final rows = [
      (localizations.tagTitle, _ownTitle(book)),
      (l10n.authorLabel, book.author),
      (l10n.narratorLabel, book.narrator),
      (l10n.seriesLabel, book.series),
      (l10n.partLabel, book.part),
      (localizations.tagDisc, book.disc),
      (localizations.tagYear, book.year),
      (
        localizations.tagGenre,
        book.genre?.toLowerCase() == "audiobook" ? null : book.genre,
      ),
      (localizations.tagPublisher, book.publisher),
    ];
    final about = [
      if (book.book case final name?)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: SelectableText(
            name,
            style: _text.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      for (final (label, value) in rows)
        if (value != null) _Row(label, value),
      if (book.description case final description?) ...[
        const SizedBox(height: 12),
        GroupBox(
          label: l10n.descriptionLabel,
          child: SelectableText(description, style: _text),
        ),
      ],
    ];
    final picture = cover == null
        ? null
        : Image.memory(
            cover!,
            height: 110,
            fit: BoxFit.contain,
            // A damaged picture is no reason to lose the book.
            errorBuilder: (context, error, stackTrace) => const SizedBox(),
          );
    final formatBox = GroupBox(
      label: l10n.formatInfoGroup,
      child: SelectableText(format, style: _text),
    );
    // Room for the first box's label, which sticks out above it.
    const padding = EdgeInsets.only(top: 8);
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < _narrowWidth
          ? SingleChildScrollView(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (picture != null) ...[
                    picture,
                    const SizedBox(height: 16),
                  ],
                  ...about,
                  const SizedBox(height: 12),
                  formatBox,
                ],
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 209,
                  child: _Scrolling(
                    padding: padding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: about,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 127,
                  child: SingleChildScrollView(
                    padding: padding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (picture != null) ...[
                          picture,
                          const SizedBox(height: 12),
                        ],
                        formatBox,
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// The file's title, unless it only says the book's name again (with the
/// series or edition after it); one that names a part or chapter stays.
String? _ownTitle(AudiobookInfo book) {
  final title = book.title;
  final name = book.book;
  if (title == null || name == null) return title;
  final repeats =
      title.toLowerCase().startsWith(name.toLowerCase()) &&
      !RegExp(
        r"\b(part|pt\.?|chapter|disc)\s*\d",
        caseSensitive: false,
      ).hasMatch(title);
  return repeats ? null : title;
}

/// A column that scrolls with its scrollbar in view, so that what is below
/// the fold is not missed.
class _Scrolling extends StatefulWidget {
  const _Scrolling({required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  State<_Scrolling> createState() => _ScrollingState();
}

class _ScrollingState extends State<_Scrolling> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _controller,
    thumbVisibility: true,
    child: SingleChildScrollView(
      controller: _controller,
      padding: widget.padding.copyWith(right: 10),
      child: widget.child,
    ),
  );
}

/// A label and what it says.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            textAlign: TextAlign.right,
            style: _text.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: SelectableText(value, style: _text)),
      ],
    ),
  );
}

/// The book's chapters, each with the time it starts.
class ChaptersTab extends StatelessWidget {
  const ChaptersTab({required this.chapters, super.key});

  final List<Chapter> chapters;

  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: chapters.length,
    itemBuilder: (context, i) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              _clock(chapters[i].start),
              textAlign: TextAlign.right,
              style: _text.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(chapters[i].title, style: _text)),
        ],
      ),
    ),
  );
}

/// `1:00:05`, or `4:09` under an hour.
String _clock(Duration time) {
  String two(int value) => "$value".padLeft(2, "0");
  final seconds = two(time.inSeconds % 60);
  return time.inHours > 0
      ? "${time.inHours}:${two(time.inMinutes % 60)}:$seconds"
      : "${time.inMinutes}:$seconds";
}
