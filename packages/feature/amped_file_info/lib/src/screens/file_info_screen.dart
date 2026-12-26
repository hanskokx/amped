import "dart:async";
import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/services.dart" show LogicalKeyboardKey;
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/file_info_bloc.dart";
import "../generated/file_info_localizations.dart";
import "../widgets/details_tabs.dart";
import "../widgets/fingerprint_image.dart";
import "../widgets/group_box.dart";
import "tag_lookup_dialog.dart";

/// The classic player's File Info dialog (`IDD_FILEINFO` with its Basic Info tab,
/// `IDD_FILEINFO_METADATA`, from FileInfo.cpp): the file name, the tag
/// fields to edit, the format and ReplayGain info, an Advanced tab listing
/// every raw tag item, an Artwork tab (`IDD_FILEINFO_ARTWORK`) to view,
/// add, replace, export and remove embedded pictures, and OK/Cancel. OK
/// writes only the fields that were changed, and the pictures when they
/// were. "Look up tags..." fills the fields from MusicBrainz (still unsaved
/// until OK).
class FileInfoScreen extends StatefulWidget {
  const FileInfoScreen({
    required this.path,
    required this.onClose,
    this.canEdit = true,
    this.lookup,
    this.source,
    super.key,
  });

  final String path;
  final bool canEdit;

  /// Where the file comes from ("Local file"), shown above its path; none
  /// shown without it.
  final String? source;

  /// Looks up tags online; no "Look up tags..." button without one.
  final TagLookupFn? lookup;

  /// Called after OK (once saved) or Cancel, with whether it was OK.
  final void Function({required bool ok}) onClose;

  @override
  State<FileInfoScreen> createState() => _FileInfoScreenState();
}

class _FileInfoScreenState extends State<FileInfoScreen> {
  final Map<TagField, TextEditingController> _controllers = {
    for (final field in TagField.values) field: TextEditingController(),
  };

  /// The ID3v1 and ID3v2 tabs' fields (an MP3's two tags, edited apart).
  final Map<TagField, TextEditingController> _v1Controllers = {
    for (final field in _id3v1Fields) field: TextEditingController(),
  };
  final Map<TagField, TextEditingController> _v2Controllers = {
    for (final field in _id3v2Fields) field: TextEditingController(),
  };

  /// The "Include ... tag in file" boxes.
  bool _includeV1 = false;
  bool _includeV2 = false;

  late final TextEditingController _path = TextEditingController(
    text: widget.path,
  );

  FileInfoState get _state => context.read<FileInfoBloc>().state;

  /// Puts what the file holds into the fields, once it was read.
  void _fill(FileTags tags) {
    setState(() {
      for (final MapEntry(key: field, value: controller)
          in _controllers.entries) {
        controller.text = tags[field];
      }
      _includeV1 = tags.id3v1 != null;
      _includeV2 = tags.id3v2 != null;
      for (final MapEntry(key: field, value: controller)
          in _v1Controllers.entries) {
        controller.text = tags.id3v1?[field] ?? "";
      }
      for (final MapEntry(key: field, value: controller)
          in _v2Controllers.entries) {
        controller.text = tags.id3v2?[field] ?? "";
      }
    });
  }

  /// Copies what the ID3v1 tab holds into the ID3v2 tab's fields, or the
  /// other way round (the "Copy to ID3v2" and "Copy to ID3v1" buttons); the
  /// other tag keeps what ID3v1 has no room for.
  void _copyId3({required bool toV2}) {
    final from = toV2 ? _v1Controllers : _v2Controllers;
    final to = toV2 ? _v2Controllers : _v1Controllers;
    setState(() {
      for (final MapEntry(key: field, value: controller) in from.entries) {
        to[field]?.text = controller.text;
      }
      if (toV2) {
        _includeV2 = true;
      } else {
        _includeV1 = true;
      }
    });
  }

  @override
  void dispose() {
    _path.dispose();
    for (final controller in [
      ..._controllers.values,
      ..._v1Controllers.values,
      ..._v2Controllers.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<TagField, String> get _changes {
    if (!widget.canEdit) return const {};
    final tags = _state.tags;
    if (tags == null || tags.error != null) return const {};
    return {
      for (final MapEntry(key: field, value: controller)
          in _controllers.entries)
        if (tags.editable.contains(field) &&
            controller.text.trim() != tags[field])
          field: controller.text.trim(),
    };
  }

  /// What the ID3v1 and ID3v2 tabs changed, or null for an MP3's tags left
  /// alone.
  Id3Edit? get _id3Edit {
    if (!widget.canEdit) return null;
    final tags = _state.tags;
    if (tags == null || tags.error != null || tags.format != TagFormat.mp3) {
      return null;
    }
    Map<TagField, String> changed(
      Map<TagField, TextEditingController> controllers,
      Map<TagField, String>? held,
    ) => {
      for (final MapEntry(key: field, value: controller) in controllers.entries)
        if (controller.text.trim() != (held?[field] ?? ""))
          field: controller.text.trim(),
    };
    final edit = Id3Edit(
      v1: changed(_v1Controllers, tags.id3v1),
      v2: changed(_v2Controllers, tags.id3v2),
      includeV1: _includeV1 == (tags.id3v1 != null) ? null : _includeV1,
      includeV2: _includeV2 == (tags.id3v2 != null) ? null : _includeV2,
    );
    return edit.isEmpty ? null : edit;
  }

  /// The "Download Artwork" button: the album's cover from the web, as a
  /// new picture.
  void _download() {
    if (!widget.canEdit) return;
    final book = _state.book;
    context.read<FileInfoBloc>().add(
      book == null
          ? FileInfoPictureDownloadRequested(
              artist: _controllers[TagField.artist]!.text.trim(),
              album: _controllers[TagField.album]!.text.trim(),
            )
          : FileInfoPictureDownloadRequested(
              artist: book.author ?? "",
              album: book.book ?? "",
              audiobook: true,
            ),
    );
  }

  /// Asks for the lookup's candidates and puts the picked one into the
  /// editable fields. Fields it has no value for keep theirs. The
  /// fingerprint goes into its (hidden) field too, so OK caches it in the
  /// file and the next lookup skips computing it.
  Future<void> _lookUp(TagLookupFn lookup) async {
    if (!widget.canEdit) return;
    final bloc = context.read<FileInfoBloc>();
    final fingerprint = _controllers[TagField.acoustIdFingerprint]!;
    // A DialogRoute, not showDialog: with windowing on, showDialog opens a
    // native window sized to its content, and on macOS that window stays
    // 0x0, an invisible modal that freezes File Info. The route draws the
    // box inside File Info's own window instead.
    final picked = await Navigator.of(context).push(
      DialogRoute<TagLookupPick>(
        context: context,
        builder: (context) => TagLookupDialog(
          path: widget.path,
          lookup: lookup,
          cachedFingerprint: fingerprint.text.trim(),
        ),
      ),
    );
    final tags = bloc.state.tags;
    if (picked == null || tags == null || !mounted) return;
    setState(() {
      final fields = {
        ...picked.candidate.fields,
        TagField.acoustIdFingerprint: picked.fingerprint,
      };
      for (final MapEntry(key: field, value: value) in fields.entries) {
        if (tags.editable.contains(field)) _controllers[field]!.text = value;
      }
    });
    bloc.add(const FileInfoLookupApplied());
    // The new tags name the album: fetch its cover too, unless the file
    // has one already (or can't hold one).
    final state = bloc.state;
    if ((state.filePictures?.editable ?? false) && !state.hasFrontCover) {
      _download();
    }
  }

  void _ok() {
    if (!widget.canEdit) {
      widget.onClose(ok: true);
      return;
    }
    context.read<FileInfoBloc>().add(
      FileInfoSaveRequested(changes: _changes, id3: _id3Edit),
    );
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<FileInfoBloc, FileInfoState>(
        listenWhen: (before, after) =>
            before.tags == null && after.tags != null,
        listener: (context, state) => _fill(state.tags!),
      ),
      BlocListener<FileInfoBloc, FileInfoState>(
        listenWhen: (before, after) => !before.saved && after.saved,
        listener: (context, state) => widget.onClose(ok: true),
      ),
    ],
    child: BlocBuilder<FileInfoBloc, FileInfoState>(
      builder: (context, state) {
        final bloc = context.read<FileInfoBloc>();
        final localizations = AppLocalizations.of(context);
        final l10n = FileInfoLocalizations.of(context);
        final tags = state.tags;
        final saveError = state.saveError;
        final book = state.book;
        final video = state.video;
        final music = book == null && video == null;
        // Music's lookup would rewrite their tags with a song's.
        final lookup = widget.canEdit && music ? widget.lookup : null;
        final chapters = book?.chapters ?? video?.chapters ?? const [];
        // A video's formats mostly have no tags to show, and its poster is
        // not for editing here.
        final advanced = video == null || tags?.error == null;
        final artwork = video == null;
        final id3Tabs =
            video == null &&
            tags != null &&
            tags.error == null &&
            tags.format == TagFormat.mp3;
        final canLookUp =
            lookup != null &&
            tags != null &&
            tags.error == null &&
            // A lookup has nothing to fill in where nothing can be written.
            tags.editable.isNotEmpty &&
            !state.saving;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                widget.onClose(ok: false),
          },
          child: PlatformTabController(
            length:
                1 +
                (chapters.isEmpty ? 0 : 1) +
                (advanced ? 1 : 0) +
                (artwork ? 1 : 0) +
                (id3Tabs ? 2 : 0),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.source case final source?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: PlatformSelectableText(
                        "${AppLocalizations.of(context).fileInfoSource}: $source",
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  PlatformTextField(
                    controller: _path,
                    readOnly: true,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  PlatformTabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      PlatformTab(
                        text: video != null
                            ? l10n.videoTab
                            : book != null
                            ? l10n.bookLabel
                            : l10n.basicInfo,
                        height: 32,
                      ),
                      if (chapters.isNotEmpty)
                        PlatformTab(
                          text: l10n.chaptersTab(chapters.length),
                          height: 32,
                        ),
                      if (advanced)
                        PlatformTab(text: l10n.advancedTab, height: 32),
                      if (artwork)
                        PlatformTab(text: l10n.artworkTab, height: 32),
                      if (id3Tabs) ...[
                        PlatformTab(text: l10n.id3v1Tab, height: 32),
                        PlatformTab(text: l10n.id3v2Tab, height: 32),
                      ],
                    ],
                  ),
                  Expanded(
                    child: tags == null
                        ? const Center(child: PlatformProgressRing())
                        : PlatformTabView(
                            children: [
                              for (final tab in [
                                if (video != null)
                                  DetailsTab(
                                    heading: video.title,
                                    rows: videoRows(video, localizations, l10n),
                                    about: video.plot,
                                    aboutLabel: l10n.plotLabel,
                                    moreRows: [(l10n.castLabel, video.cast)],
                                    format: _FormatInfo.ofVideo(
                                      widget.path,
                                      tags,
                                      l10n,
                                    ),
                                    cover: video.poster,
                                  )
                                else if (book == null)
                                  _BasicInfoTab(
                                    tags: tags,
                                    controllers: _controllers,
                                    canEdit: widget.canEdit,
                                  )
                                else
                                  DetailsTab(
                                    heading: book.book,
                                    rows: audiobookRows(
                                      book,
                                      localizations,
                                      l10n,
                                    ),
                                    about: book.description,
                                    aboutLabel: l10n.descriptionLabel,
                                    format: _FormatInfo.describe(tags, l10n),
                                    cover: coverOf(state.pictures)?.data,
                                  ),
                                if (chapters.isNotEmpty)
                                  ChaptersTab(chapters: chapters),
                                if (advanced) _AdvancedTab(tags: tags),
                                if (artwork)
                                  _ArtworkTab(
                                    file: state.filePictures,
                                    pictures: state.pictures,
                                    selected: state.selectedPicture,
                                    newType: state.newPictureType,
                                    notAnImage: state.notAnImage,
                                    onSelect: (index) => bloc.add(
                                      FileInfoPictureSelected(index),
                                    ),
                                    onNewType: (type) => bloc.add(
                                      FileInfoPictureTypeChanged(type),
                                    ),
                                    onLoad: () => bloc.add(
                                      const FileInfoPictureLoadRequested(
                                        replaceSelected: false,
                                      ),
                                    ),
                                    onDownload: _download,
                                    downloading: state.downloading,
                                    noDownload: state.noDownload,
                                    canStore:
                                        widget.canEdit &&
                                        bloc.api.canStoreImage,
                                    storedInDatabase: state.storedInDatabase,
                                    onChange: () => bloc.add(
                                      const FileInfoPictureLoadRequested(
                                        replaceSelected: true,
                                      ),
                                    ),
                                    onSaveAs: !bloc.api.canExportImage
                                        ? null
                                        : () => bloc.add(
                                            const FileInfoPictureExported(),
                                          ),
                                    onDelete: () => bloc.add(
                                      const FileInfoPictureDeleted(),
                                    ),
                                    canEdit: widget.canEdit,
                                  ),
                                if (id3Tabs) ...[
                                  _Id3Tab(
                                    version: 1,
                                    tags: tags,
                                    controllers: _v1Controllers,
                                    include: _includeV1,
                                    canEdit: widget.canEdit,
                                    onInclude: (value) =>
                                        setState(() => _includeV1 = value),
                                    onCopy: () => _copyId3(toV2: true),
                                  ),
                                  _Id3Tab(
                                    version: 2,
                                    tags: tags,
                                    controllers: _v2Controllers,
                                    include: _includeV2,
                                    canEdit: widget.canEdit,
                                    onInclude: (value) =>
                                        setState(() => _includeV2 = value),
                                    onCopy: () => _copyId3(toV2: false),
                                  ),
                                ],
                              ])
                                // Room for the group boxes' labels, which stick
                                // out above them and the tab view would clip.
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: tab,
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final lookUp = lookup == null
                          ? null
                          : PlatformTooltip(
                              message: l10n.lookUpTagsTooltip,
                              child: PlatformOutlinedButton(
                                onPressed: canLookUp
                                    ? () => unawaited(_lookUp(lookup))
                                    : null,
                                child: Text(l10n.lookUpTagsEllipsis),
                              ),
                            );
                      final status = saveError != null
                          ? Text(
                              l10n.fileInfoWriteError(
                                saveError.describe(localizations),
                              ),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 12,
                              ),
                            )
                          : state.lookupApplied
                          ? Text(
                              l10n.tagLookupApplied,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            )
                          : null;
                      final ok = PlatformFilledButton(
                        onPressed: tags == null || state.saving ? null : _ok,
                        child: Text(localizations.ok),
                      );
                      final cancel = PlatformOutlinedButton(
                        onPressed: state.saving
                            ? null
                            : () => widget.onClose(ok: false),
                        child: Text(localizations.cancel),
                      );
                      // On a phone the message has a line of its own, and the
                      // buttons wrap.
                      if (constraints.maxWidth < _narrowWidth) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ?status,
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              children: [?lookUp, ok, cancel],
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          if (lookUp != null) ...[
                            lookUp,
                            const SizedBox(width: 8),
                          ],
                          Expanded(child: status ?? const SizedBox()),
                          ok,
                          const SizedBox(width: 8),
                          cancel,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Narrower than this, boxes that stand side by side are stacked.
const double _narrowWidth = 480;

/// The Basic Info tab: the Metadata box beside Format Info and Replay Gain.
class _BasicInfoTab extends StatelessWidget {
  const _BasicInfoTab({
    required this.tags,
    required this.controllers,
    required this.canEdit,
  });

  final FileTags tags;
  final Map<TagField, TextEditingController> controllers;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = FileInfoLocalizations.of(context);
    final error = tags.error;
    final metadata = GroupBox(
      label: l10n.metadataGroup,
      child: error != null
          ? Text(l10n.fileInfoReadError(error.describe(localizations)))
          : _MetadataFields(
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupBox(
          label: l10n.formatInfoGroup,
          child: PlatformSelectableText(
            _FormatInfo.describe(tags, l10n),
            style: const TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(height: 8),
        GroupBox(
          label: l10n.replayGainGroup,
          child: PlatformSelectableText(
            [
              if (tags.stream.replayGain["track_gain"] case final gain?)
                l10n.replayGainTrack(gain),
              if (tags.stream.replayGain["album_gain"] case final gain?)
                l10n.replayGainAlbum(gain),
            ].join("\n"),
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < _narrowWidth
          // One column, as on a phone.
          ? SingleChildScrollView(
              // Room for the first box's label, which sticks out above it.
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [metadata, const SizedBox(height: 12), details],
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 209, child: metadata),
                const SizedBox(width: 8),
                Expanded(flex: 127, child: details),
              ],
            ),
    );
  }
}

/// The fields of an MP3's ID3v1 tab (ID3v1.1: `IDD_FILEINFO_ID3V1`) and
/// ID3v2 tab (`IDD_FILEINFO_ID3V2`).
const List<TagField> _id3v1Fields = [
  TagField.track,
  TagField.title,
  TagField.artist,
  TagField.album,
  TagField.year,
  TagField.genre,
  TagField.comment,
];
const List<TagField> _id3v2Fields = [
  TagField.track,
  TagField.disc,
  TagField.bpm,
  TagField.title,
  TagField.artist,
  TagField.album,
  TagField.albumArtist,
  TagField.year,
  TagField.genre,
  TagField.comment,
  TagField.composer,
  TagField.publisher,
];

/// The ID3v1 or ID3v2 tab: one tag's fields, edited apart from the other
/// tag's, with the box to keep the tag in the file and the button that
/// copies its fields to the other tag.
class _Id3Tab extends StatelessWidget {
  const _Id3Tab({
    required this.version,
    required this.tags,
    required this.controllers,
    required this.include,
    required this.canEdit,
    required this.onInclude,
    required this.onCopy,
  });

  final int version;
  final FileTags tags;
  final Map<TagField, TextEditingController> controllers;
  final bool include;
  final bool canEdit;
  final ValueChanged<bool> onInclude;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = FileInfoLocalizations.of(context);
    final v1 = version == 1;
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: v1 ? 330 : 420,
        child: GroupBox(
          label: v1 ? l10n.id3v1Tab : l10n.id3v2Tab,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PlatformCheckboxListTile(
                  key: ValueKey("id3v$version.include"),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: include,
                  title: Text(
                    v1 ? l10n.includeId3v1 : l10n.includeId3v2,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onChanged: canEdit
                      ? (value) => onInclude(value ?? false)
                      : null,
                ),
                Row(
                  children: [
                    _Label(localizations.tagTrack),
                    SizedBox(width: 64, child: _Id3Field(this, TagField.track)),
                    if (!v1) ...[
                      _Label(localizations.tagDisc, width: 52),
                      Expanded(child: _Id3Field(this, TagField.disc)),
                      _Label(localizations.tagBpm, width: 40),
                      Expanded(child: _Id3Field(this, TagField.bpm)),
                    ],
                  ],
                ),
                _Id3Row(this, localizations.tagTitle, TagField.title),
                _Id3Row(this, localizations.tagArtist, TagField.artist),
                _Id3Row(this, localizations.tagAlbum, TagField.album),
                if (!v1)
                  _Id3Row(
                    this,
                    localizations.tagAlbumArtist,
                    TagField.albumArtist,
                  ),
                Row(
                  children: [
                    _Label(localizations.tagYear),
                    SizedBox(width: 64, child: _Id3Field(this, TagField.year)),
                    _Label(localizations.tagGenre, width: 52),
                    Expanded(
                      child: _GenreField(
                        key: ValueKey("id3v$version.genre"),
                        controller: controllers[TagField.genre]!,
                        enabled: include && canEdit,
                      ),
                    ),
                  ],
                ),
                _Id3Row(
                  this,
                  localizations.tagComment,
                  TagField.comment,
                  lines: v1 ? 1 : 3,
                ),
                if (!v1) ...[
                  _Id3Row(this, localizations.tagComposer, TagField.composer),
                  _Id3Row(this, localizations.tagPublisher, TagField.publisher),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: PlatformOutlinedButton(
                      key: ValueKey("id3v$version.copy"),
                      onPressed: include && canEdit ? onCopy : null,
                      child: Text(
                        v1 ? l10n.copyToId3v2 : l10n.copyToId3v1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One text box of an [_Id3Tab].
class _Id3Field extends StatelessWidget {
  const _Id3Field(this.tab, this.field, {this.lines = 1});

  final _Id3Tab tab;
  final TagField field;
  final int lines;

  @override
  Widget build(BuildContext context) => PlatformTextField(
    key: ValueKey("id3v${tab.version}.${field.name}"),
    controller: tab.controllers[field],
    enabled: tab.include && tab.canEdit,
    minLines: lines,
    maxLines: lines,
    style: const TextStyle(fontSize: 12),
    decoration: const InputDecoration(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      border: OutlineInputBorder(),
    ),
  );
}

/// A labeled text box of an [_Id3Tab].
class _Id3Row extends StatelessWidget {
  const _Id3Row(this.tab, this.label, this.field, {this.lines = 1});

  final _Id3Tab tab;
  final String label;
  final TagField field;
  final int lines;

  @override
  Widget build(BuildContext context) => _FieldRow(
    label: label,
    child: _Id3Field(tab, field, lines: lines),
  );
}

/// The Format Info box's text.
abstract final class _FormatInfo {
  /// [describe], naming by its extension a video whose tags can't be read.
  static String ofVideo(
    String path,
    FileTags tags,
    FileInfoLocalizations l10n,
  ) {
    if (tags.format != TagFormat.unknown) return describe(tags, l10n);
    return [
      path.substring(path.lastIndexOf(".") + 1).toUpperCase(),
      if (tags.stream.fileSize case final size?) l10n.formatInfoSize(size),
    ].join("\n");
  }

  static String describe(FileTags tags, FileInfoLocalizations l10n) {
    final stream = tags.stream;
    final channels = stream.channels;
    return [
      switch (tags.format) {
        TagFormat.mp3 => l10n.formatMp3,
        TagFormat.flac => l10n.formatFlac,
        TagFormat.oggVorbis => l10n.formatOggVorbis,
        TagFormat.oggOpus => l10n.formatOggOpus,
        TagFormat.oggSpeex => l10n.formatOggSpeex,
        TagFormat.oggFlac => l10n.formatOggFlac,
        TagFormat.apeTagged => l10n.formatApeTagged,
        TagFormat.wav => l10n.formatWav,
        TagFormat.mp4 => l10n.formatMp4,
        TagFormat.unknown => l10n.formatUnknown,
      },
      if (tags.tagTypes.isEmpty)
        l10n.formatInfoNoTags
      else
        l10n.formatInfoTags(tags.tagTypes.join(", ")),
      if (stream.fileSize case final size?) l10n.formatInfoSize(size),
      if (stream.duration case final duration?)
        l10n.formatInfoLength(duration.inSeconds),
      if (stream.bitrate case final kbps?) l10n.formatInfoBitrate(kbps),
      if (stream.sampleRate case final hz?) l10n.formatInfoSampleRate(hz),
      if (channels != null)
        switch (channels) {
          1 => l10n.channelsMono,
          2 => l10n.channelsStereo,
          _ => l10n.channelsCount(channels),
        },
    ].join("\n");
  }
}

/// The Metadata box's fields, laid out as in `IDD_FILEINFO_METADATA`.
class _MetadataFields extends StatelessWidget {
  const _MetadataFields({
    required this.tags,
    required this.controllers,
    required this.canEdit,
  });

  final FileTags tags;
  final Map<TagField, TextEditingController> controllers;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Label(localizations.tagTrack),
              Expanded(
                child: _TagTextField(
                  field: TagField.track,
                  tags: tags,
                  controllers: controllers,
                  canEdit: canEdit,
                ),
              ),
              _Label(localizations.tagDisc, width: 52),
              Expanded(
                child: _TagTextField(
                  field: TagField.disc,
                  tags: tags,
                  controllers: controllers,
                  canEdit: canEdit,
                ),
              ),
              _Label(localizations.tagBpm, width: 40),
              Expanded(
                child: _TagTextField(
                  field: TagField.bpm,
                  tags: tags,
                  controllers: controllers,
                  canEdit: canEdit,
                ),
              ),
            ],
          ),
          _FieldRow(
            label: localizations.tagTitle,
            child: _TagTextField(
              field: TagField.title,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
          ),
          _FieldRow(
            label: localizations.tagArtist,
            child: _TagTextField(
              field: TagField.artist,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
          ),
          _FieldRow(
            label: localizations.tagAlbum,
            child: _TagTextField(
              field: TagField.album,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
          ),
          _FieldRow(
            label: localizations.tagAlbumArtist,
            child: _TagTextField(
              field: TagField.albumArtist,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
          ),
          // A narrow window shrinks the Year box, so the row always fits.
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                _Label(localizations.tagYear),
                SizedBox(
                  width: (constraints.maxWidth - 80 - 52 - 72).clamp(
                    24.0,
                    64.0,
                  ),
                  child: _TagTextField(
                    field: TagField.year,
                    tags: tags,
                    controllers: controllers,
                    canEdit: canEdit,
                  ),
                ),
                _Label(localizations.tagGenre, width: 52),
                Expanded(
                  child: _GenreField(
                    controller: controllers[TagField.genre]!,
                    enabled: canEdit && tags.editable.contains(TagField.genre),
                  ),
                ),
              ],
            ),
          ),
          _FieldRow(
            label: localizations.tagComment,
            child: _TagTextField(
              field: TagField.comment,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
              lines: 3,
            ),
          ),
          _FieldRow(
            label: localizations.tagComposer,
            child: _TagTextField(
              field: TagField.composer,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
          ),
          _FieldRow(
            label: localizations.tagPublisher,
            child: _TagTextField(
              field: TagField.publisher,
              tags: tags,
              controllers: controllers,
              canEdit: canEdit,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(label),
        Expanded(child: child),
      ],
    ),
  );
}

/// A right-aligned field label (`RTEXT`).
class _Label extends StatelessWidget {
  const _Label(this.text, {this.width = 80});

  final String text;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Padding(
      padding: const EdgeInsets.only(right: 6, top: 6),
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: const TextStyle(fontSize: 12),
      ),
    ),
  );
}

class _TagTextField extends StatelessWidget {
  const _TagTextField({
    required this.field,
    required this.tags,
    required this.controllers,
    required this.canEdit,
    this.lines = 1,
  });

  final TagField field;
  final FileTags tags;
  final Map<TagField, TextEditingController> controllers;
  final bool canEdit;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final l10n = FileInfoLocalizations.of(context);
    final enabled = canEdit && tags.editable.contains(field);
    return PlatformTooltip(
      message: enabled ? "" : l10n.fileInfoNotEditable,
      child: PlatformTextField(
        key: ValueKey(field),
        controller: controllers[field],
        enabled: enabled,
        minLines: lines,
        maxLines: lines,
        style: const TextStyle(fontSize: 12),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          border: OutlineInputBorder(),
        ),
      ),
    );
  }
}

/// The genre combo box: free text, with the genre list to pick from.
class _GenreField extends StatelessWidget {
  const _GenreField({
    required this.controller,
    required this.enabled,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;

  static final List<String> _sorted = [...id3Genres]
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  @override
  Widget build(BuildContext context) => PlatformTextField(
    key: key ?? const ValueKey(TagField.genre),
    controller: controller,
    enabled: enabled,
    style: const TextStyle(fontSize: 12),
    decoration: InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      border: const OutlineInputBorder(),
      suffixIconConstraints: const BoxConstraints(maxHeight: 32),
      suffixIcon: PlatformPopupMenuButton<String>(
        enabled: enabled,
        tooltip: FileInfoLocalizations.of(context).genreListTooltip,
        icon: const PlatformGlyph(Icons.arrow_drop_down, size: 18),
        padding: EdgeInsets.zero,
        onSelected: (genre) => controller.text = genre,
        itemBuilder: (context) => [
          for (final genre in _sorted)
            PlatformPopupMenuItem(value: genre, height: 28, child: Text(genre)),
        ],
      ),
    ),
  );
}

/// The Advanced tab: every raw tag item, by name and value.
class _AdvancedTab extends StatelessWidget {
  const _AdvancedTab({required this.tags});

  final FileTags tags;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = FileInfoLocalizations.of(context);
    if (tags.raw.isEmpty) {
      return Center(child: Text(l10n.fileInfoNoRawTags));
    }
    return SingleChildScrollView(
      child: Table(
        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
        border: TableBorder.all(color: Theme.of(context).dividerColor),
        children: [
          TableRow(
            children: [
              _Cell(l10n.tagNameColumn, bold: true),
              _Cell(l10n.tagValueColumn, bold: true),
            ],
          ),
          for (final entry in tags.raw)
            if (_fingerprintRow(entry) case (final text, final png))
              TableRow(
                children: [
                  _Cell(localizations.tagAcoustIdFingerprint),
                  Padding(
                    padding: const EdgeInsets.all(3),
                    child: FingerprintImage(png: png, semanticLabel: text),
                  ),
                ],
              )
            else
              TableRow(children: [_Cell(entry.name), _Cell(entry.value)]),
        ],
      ),
    );
  }
}

/// The fingerprint text and its image when [entry] is an AcoustID
/// fingerprint that decodes; otherwise null, and it shows as text.
(String, Uint8List)? _fingerprintRow(TagEntry entry) {
  final text = fingerprintOfTagEntry(entry.name, entry.value);
  if (text == null) return null;
  final png = fingerprintPngOrNull(text);
  return png == null ? null : (text, png);
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.bold = false});

  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    child: PlatformSelectableText(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: bold ? FontWeight.bold : null,
      ),
    ),
  );
}

/// The Artwork tab (`IDD_FILEINFO_ARTWORK`): the pictures by type, the type
/// for new ones and Load Artwork... on the left; the selected picture with
/// its details, Change..., Save As... and Delete on the right. Changes are
/// written on OK.
class _ArtworkTab extends StatelessWidget {
  const _ArtworkTab({
    required this.file,
    required this.pictures,
    required this.selected,
    required this.newType,
    required this.notAnImage,
    required this.onSelect,
    required this.onNewType,
    required this.onLoad,
    required this.onDownload,
    required this.downloading,
    required this.noDownload,
    required this.canStore,
    required this.storedInDatabase,
    required this.onChange,
    required this.onSaveAs,
    required this.onDelete,
    required this.canEdit,
  });

  /// What the file holds; `null` while it's being read.
  final FilePictures? file;
  final List<EmbeddedPicture> pictures;
  final int? selected;
  final ArtworkType newType;
  final bool notAnImage;
  final ValueChanged<int> onSelect;
  final ValueChanged<ArtworkType> onNewType;
  final VoidCallback onLoad;
  final VoidCallback onDownload;
  final bool downloading;
  final bool noDownload;
  final bool canStore;
  final bool storedInDatabase;
  final VoidCallback onChange;
  final VoidCallback? onSaveAs;
  final VoidCallback onDelete;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = FileInfoLocalizations.of(context);
    final file = this.file;
    if (file == null) return const Center(child: PlatformProgressRing());
    final editable = canEdit && file.editable;
    final index = selected;
    final picture = index == null ? null : pictures[index];
    const style = TextStyle(fontSize: 12);
    final button = OutlinedButton.styleFrom(
      textStyle: const TextStyle(fontSize: 13),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      visualDensity: VisualDensity.compact,
    );
    final shown = GroupBox(
      label: picture == null
          ? l10n.noImage
          : _ArtworkDetails.describe(picture, l10n),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: picture == null
                ? const SizedBox()
                : Image.memory(
                    picture.data,
                    key: ObjectKey(picture),
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stackTrace) =>
                        Text(l10n.noImage, style: style),
                  ),
          ),
          const SizedBox(width: 8),
          IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PlatformOutlinedButton(
                  style: button,
                  onPressed: picture != null && editable ? onChange : null,
                  child: Text(
                    l10n.changeArtwork,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(height: 4),
                PlatformOutlinedButton(
                  style: button,
                  onPressed: picture != null ? onSaveAs : null,
                  child: Text(
                    localizations.saveArtworkAs,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(height: 4),
                PlatformOutlinedButton(
                  style: button,
                  onPressed: picture != null && editable ? onDelete : null,
                  child: Text(
                    l10n.deleteArtwork,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => GroupBox(
        label: l10n.artworkEditorGroup,
        child: constraints.maxWidth < _narrowWidth
            // The picture under the list, all of it scrolling.
            ? SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ArtworkChooser(this, narrow: true),
                    const SizedBox(height: 16),
                    SizedBox(height: 240, child: shown),
                  ],
                ),
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 170,
                    child: _ArtworkChooser(this, narrow: false),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: shown),
                ],
              ),
      ),
    );
  }
}

/// [child] in the height left over, or [height] when there is no limit.
class _Fill extends StatelessWidget {
  const _Fill({required this.fixed, required this.height, required this.child});

  final bool fixed;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      fixed ? SizedBox(height: height, child: child) : Expanded(child: child);
}

/// The list of pictures, the kind of a new one, and the buttons that load and
/// download.
class _ArtworkChooser extends StatelessWidget {
  const _ArtworkChooser(this.tab, {required this.narrow});

  final _ArtworkTab tab;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final _ArtworkTab(
      :pictures,
      :newType,
      :onSelect,
      :onNewType,
      :onLoad,
      :onDownload,
      :downloading,
      :noDownload,
      :canStore,
      :storedInDatabase,
      :notAnImage,
    ) = tab;
    final localizations = AppLocalizations.of(context);
    final l10n = FileInfoLocalizations.of(context);
    final file = tab.file!;
    final error = file.error;
    final editable = tab.canEdit && file.editable;
    final index = tab.selected;
    const style = TextStyle(fontSize: 12);
    final button = OutlinedButton.styleFrom(
      textStyle: const TextStyle(fontSize: 13),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      visualDensity: VisualDensity.compact,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Fill(
          fixed: narrow,
          height: 96,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).dividerColor,
              ),
            ),
            child: ListView.builder(
              itemCount: pictures.length,
              itemBuilder: (context, i) => PlatformListTile(
                key: ValueKey(("picture", i)),
                dense: true,
                visualDensity: VisualDensity.compact,
                selected: i == index,
                title: Text(
                  artworkTypeName(l10n, pictures[i].type),
                  style: style,
                ),
                onTap: () => onSelect(i),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(l10n.artworkTypeLabel, style: style),
        PlatformDropdownButton<ArtworkType>(
          key: const ValueKey("artworkType"),
          value: newType,
          isDense: true,
          isExpanded: true,
          style: style.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onChanged: editable && file.keepsTypes
              ? (type) {
                  if (type != null) onNewType(type);
                }
              : null,
          items: [
            for (final type in ArtworkType.values)
              PlatformDropdownMenuItem(
                value: type,
                child: Text(
                  artworkTypeName(l10n, type),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        PlatformOutlinedButton.icon(
          style: button,
          onPressed: editable ? onLoad : null,
          icon: const PlatformGlyph(Icons.upload, size: 16),
          label: Text(l10n.uploadArtwork, maxLines: 1),
        ),
        const SizedBox(height: 4),
        PlatformOutlinedButton.icon(
          style: button,
          onPressed: (editable || (canStore && error == null)) && !downloading
              ? onDownload
              : null,
          icon: const PlatformGlyph(Icons.download, size: 16),
          label: Text(l10n.downloadArtwork, maxLines: 1),
        ),
        if (noDownload)
          Text(l10n.artworkNotFound, style: style)
        else if (storedInDatabase)
          Text(l10n.artworkStoredInDatabase, style: style),
        if (error != null)
          Text(
            l10n.fileInfoPicturesReadError(
              error.describe(localizations),
            ),
            style: style.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          )
        else if (!file.editable)
          Text(l10n.artworkNotEditable, style: style)
        else if (notAnImage)
          Text(
            l10n.artworkNotAnImage,
            style: style.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
      ],
    );
  }
}

/// The picture frame's caption (`IDS_ARTWORK_DETAILS`).
abstract final class _ArtworkDetails {
  static String describe(
    EmbeddedPicture picture,
    FileInfoLocalizations l10n,
  ) {
    final size = picture.size;
    final format = picture.formatName;
    return l10n.artworkDetails(
      artworkTypeName(l10n, picture.type),
      size == null ? "?" : "${size.$1}",
      size == null ? "?" : "${size.$2}",
      l10n.artworkOriginEmbedded,
      format.isEmpty ? l10n.unknownMime : format,
    );
  }
}

/// The name shown for a picture [type].
String artworkTypeName(
  FileInfoLocalizations l10n,
  ArtworkType type,
) => switch (type) {
  ArtworkType.other => l10n.artworkTypeOther,
  ArtworkType.fileIcon => l10n.artworkTypeFileIcon,
  ArtworkType.otherFileIcon => l10n.artworkTypeOtherFileIcon,
  ArtworkType.frontCover => l10n.artworkTypeFrontCover,
  ArtworkType.backCover => l10n.artworkTypeBackCover,
  ArtworkType.leaflet => l10n.artworkTypeLeaflet,
  ArtworkType.media => l10n.artworkTypeMedia,
  ArtworkType.leadArtist => l10n.artworkTypeLeadArtist,
  ArtworkType.artist => l10n.artworkTypeArtist,
  ArtworkType.conductor => l10n.artworkTypeConductor,
  ArtworkType.band => l10n.artworkTypeBand,
  ArtworkType.composer => l10n.artworkTypeComposer,
  ArtworkType.lyricist => l10n.artworkTypeLyricist,
  ArtworkType.recordingLocation => l10n.artworkTypeRecordingLocation,
  ArtworkType.duringRecording => l10n.artworkTypeDuringRecording,
  ArtworkType.duringPerformance => l10n.artworkTypeDuringPerformance,
  ArtworkType.videoCapture => l10n.artworkTypeVideoCapture,
  ArtworkType.brightFish => l10n.artworkTypeBrightFish,
  ArtworkType.illustration => l10n.artworkTypeIllustration,
  ArtworkType.bandLogo => l10n.artworkTypeBandLogo,
  ArtworkType.publisherLogo => l10n.artworkTypePublisherLogo,
};
