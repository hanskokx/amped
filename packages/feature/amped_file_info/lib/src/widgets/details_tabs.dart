import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_tags/amped_tags.dart";
import "package:material_ui/material_ui.dart";

import "../generated/file_info_localizations.dart";
import "group_box.dart";

const TextStyle _text = TextStyle(fontSize: 12);

/// Narrower than this, the cover and format go under the book.
const double _narrowWidth = 480;

/// What File Info shows in place of the music fields: an audiobook's or a
/// video's details and what it is about, read only, beside its picture and
/// format.
class DetailsTab extends StatelessWidget {
  const DetailsTab({
    required this.rows,
    required this.aboutLabel,
    required this.format,
    this.heading,
    this.about,
    this.moreRows = const [],
    this.cover,
    super.key,
  });

  /// The book's name or the video's title.
  final String? heading;

  /// Labels and values; one with no value has no row.
  final List<(String, String?)> rows;

  /// The description or plot, and what the box around it is called.
  final String? about;
  final String aboutLabel;

  /// Rows that run long, shown under [about] so they don't push it away.
  final List<(String, String?)> moreRows;

  /// The Format Info text.
  final String format;
  final Uint8List? cover;

  @override
  Widget build(BuildContext context) {
    final l10n = FileInfoLocalizations.of(context);
    final details = [
      if (heading case final heading?)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: PlatformSelectableText(
            heading,
            style: _text.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      for (final (label, value) in rows)
        if (value != null) _Row(label, value),
      if (about case final about?) ...[
        const SizedBox(height: 12),
        GroupBox(
          label: aboutLabel,
          child: PlatformSelectableText(about, style: _text),
        ),
        const SizedBox(height: 8),
      ],
      for (final (label, value) in moreRows)
        if (value != null) _Row(label, value),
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
      child: PlatformSelectableText(format, style: _text),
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
                  ...details,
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
                      children: details,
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

/// A book's name, people and the rest, without what only repeats itself.
List<(String, String?)> audiobookRows(
  AudiobookInfo book,
  AppLocalizations localizations,
  FileInfoLocalizations l10n,
) => [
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

/// A movie's or an episode's details.
List<(String, String?)> videoRows(
  VideoInfo video,
  AppLocalizations localizations,
  FileInfoLocalizations l10n,
) {
  final duration = video.duration;
  final resolution = video.resolution;
  return [
    (l10n.showLabel, video.show),
    (l10n.seasonLabel, video.season),
    (l10n.episodeLabel, video.episode),
    (l10n.airDateLabel, video.aired),
    // An episode's air date says its year.
    (localizations.tagYear, video.aired == null ? video.year : null),
    (l10n.taglineLabel, video.tagline),
    (l10n.directorLabel, video.director),
    (l10n.writersLabel, video.writers),
    (l10n.studioLabel, video.studio),
    (localizations.tagGenre, video.genre),
    (l10n.ratingLabel, video.rating),
    (l10n.certificateLabel, video.certificate),
    (localizations.mlColumnLength, duration == null ? null : _clock(duration)),
    (
      l10n.resolutionLabel,
      resolution == null ? null : "${resolution.width}x${resolution.height}",
    ),
  ];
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
  Widget build(BuildContext context) => PlatformScrollbar(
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
        Expanded(child: PlatformSelectableText(value, style: _text)),
      ],
    ),
  );
}

/// The book's or video's chapters, each with the time it starts.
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
          Expanded(
            child: Text(
              chapters[i].title.isEmpty
                  ? FileInfoLocalizations.of(context).chapterNumber(i + 1)
                  : chapters[i].title,
              style: _text,
            ),
          ),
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
