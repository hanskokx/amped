import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../classes/audio_disc.dart";
import "../classes/disc_edits.dart";
import "../generated/audio_cd_localizations.dart";

/// The window that edits what is known of a disc: its album, artist and year
/// and its tracks in a list, or just some of its tracks when [tracks] is given.
/// What was changed comes back as [DiscEdits], with only the fields that were
/// changed, so a field that was left alone keeps following what is found.
class DiscMetadataEditor extends StatefulWidget {
  const DiscMetadataEditor({
    required this.disc,
    required this.onSave,
    required this.onCancel,
    this.tracks,
    super.key,
  });

  final AudioDisc disc;

  /// The tracks to edit; null for the whole disc.
  final Set<int>? tracks;

  final ValueChanged<DiscEdits> onSave;
  final VoidCallback onCancel;

  @override
  State<DiscMetadataEditor> createState() => _DiscMetadataEditorState();
}

class _DiscMetadataEditorState extends State<DiscMetadataEditor> {
  late final TextEditingController _album;
  late final TextEditingController _artist;
  late final TextEditingController _year;
  final Map<int, TextEditingController> _titles = {};
  final Map<int, TextEditingController> _artists = {};
  late final List<int> _numbers;

  bool get _wholeDisc => widget.tracks == null;

  @override
  void initState() {
    super.initState();
    final metadata = widget.disc.metadata;
    _album = TextEditingController(text: metadata.album ?? "");
    _artist = TextEditingController(text: metadata.artist ?? "");
    _year = TextEditingController(text: "${metadata.year ?? ""}");
    _numbers = [
      for (final number in widget.disc.trackNumbers)
        if (widget.tracks?.contains(number) ?? true) number,
    ];
    for (final number in _numbers) {
      _titles[number] = TextEditingController(
        text: metadata.track(number)?.title ?? "",
      );
      _artists[number] = TextEditingController(
        text: metadata.track(number)?.artist ?? "",
      );
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _album,
      _artist,
      _year,
      ..._titles.values,
      ..._artists.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// [text] when it was typed over [before], else null.
  String? _changed(String text, String? before) {
    final typed = text.trim();
    return typed.isEmpty || typed == (before ?? "") ? null : typed;
  }

  void _save() {
    final metadata = widget.disc.metadata;
    final year = int.tryParse(_year.text.trim());
    widget.onSave(
      DiscEdits(
        album: _wholeDisc ? _changed(_album.text, metadata.album) : null,
        artist: _wholeDisc ? _changed(_artist.text, metadata.artist) : null,
        year: _wholeDisc && year != null && year != metadata.year ? year : null,
        tracks: {
          for (final number in _numbers)
            number: TrackEdit(
              title: _changed(
                _titles[number]!.text,
                metadata.track(number)?.title,
              ),
              artist: _changed(
                _artists[number]!.text,
                metadata.track(number)?.artist,
              ),
            ),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AudioCdLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.editHint,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
          const SizedBox(height: 12),
          if (_wholeDisc) ...[
            PlatformTextField(
              controller: _album,
              decoration: InputDecoration(
                labelText: l10n.editAlbum,
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: PlatformTextField(
                    controller: _artist,
                    decoration: InputDecoration(
                      labelText: l10n.editArtist,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: PlatformTextField(
                    controller: _year,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.editYear,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.editTracksHeading, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
          ],
          Expanded(
            child: ListView.builder(
              itemCount: _numbers.length,
              itemBuilder: (context, index) {
                final number = _numbers[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text("$number", textAlign: TextAlign.end),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: PlatformTextField(
                          controller: _titles[number],
                          decoration: InputDecoration(
                            labelText: l10n.editTrackTitle,
                            hintText: l10n.discTrack(number),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: PlatformTextField(
                          controller: _artists[number],
                          decoration: InputDecoration(
                            labelText: l10n.editTrackArtist,
                            hintText: widget.disc.metadata.artist,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PlatformTextButton(
                onPressed: widget.onCancel,
                child: Text(l10n.editCancel),
              ),
              const SizedBox(width: 8),
              PlatformFilledButton(
                onPressed: _save,
                child: Text(l10n.editSave),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
