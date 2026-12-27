import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// Asks which source to take an item from when more than one has it. Returns
/// null when the user cancels the action.
Future<ChosenSource?> showSourceChoice(
  BuildContext context,
  SourcePromptRequest request,
) => showPlatformSheet<ChosenSource>(
  context: context,
  showDragHandle: true,
  builder: (context) => SourceChoiceSheet(request),
);

/// What a copy's source reports of its sound, as "320 kbps · 44.1 kHz ·
/// Stereo", or null when it reports none of it.
String? describeQuality(AppLocalizations text, SourcedTrack copy) {
  final tags = copy.tags;
  final parts = [
    if (tags.bitrate case final kbps? when kbps > 0)
      text.sourceChoiceKbps(kbps),
    if (tags.sampleRate case final hz? when hz > 0)
      text.sourceChoiceKhz(
        (hz / 1000).toStringAsFixed(hz % 1000 == 0 ? 0 : 1),
      ),
    if (tags.channels case final channels? when channels > 0)
      switch (channels) {
        1 => text.sourceChoiceMono,
        2 => text.sourceChoiceStereo,
        _ => text.sourceChoiceChannels(channels),
      },
  ];
  return parts.isEmpty ? null : parts.join(" · ");
}

/// The sheet that asks which copy of an item to use: one row for each source
/// that has it, with the source's logo and what it says of the copy's sound.
class SourceChoiceSheet extends StatefulWidget {
  const SourceChoiceSheet(this.request, {super.key});

  final SourcePromptRequest request;

  @override
  State<SourceChoiceSheet> createState() => _SourceChoiceSheetState();
}

class _SourceChoiceSheetState extends State<SourceChoiceSheet> {
  bool _remember = false;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final request = widget.request;
    final tags = request.item.primary.tags;
    final best = request.item.best;
    final byline = [
      if (tags.artist case final artist? when artist.isNotEmpty) artist,
      if (tags.album case final album? when album.isNotEmpty) album,
    ].join(" · ");
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tags.title ?? request.item.primary.path,
              style: theme.textTheme.titleLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (byline.isNotEmpty)
              Text(
                byline,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 8),
            Text(text.sourceChoiceMessage),
            const SizedBox(height: 12),
            for (final option in request.options)
              _Option(
                option,
                isBest: identical(option, best),
                onTap: () => Navigator.of(
                  context,
                ).pop(ChosenSource(option.sourceId, remember: _remember)),
              ),
            if (request.remaining > 0)
              PlatformSwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                value: _remember,
                title: Text(text.sourceChoiceRemember(request.remaining)),
                onChanged: (value) => setState(() => _remember = value),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: PlatformTextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(this.copy, {required this.isBest, required this.onTap});

  final SourcedTrack copy;
  final bool isBest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final type = copy.type;
    final quality = describeQuality(text, copy);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PlatformMaterial(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: PlatformInkWell(
          key: ValueKey("choice:${copy.sourceId}"),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (type != null)
                  SourceTypeIcon(type)
                else
                  Container(
                    width: SourceTypeIcon.size,
                    height: SourceTypeIcon.size,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: PlatformGlyph(
                      Icons.smartphone,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy.label,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        type?.title(text) ?? text.sourceChoiceThisDevice,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        quality ?? text.sourceChoiceNoDetails,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: quality == null ? muted : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isBest)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      text.sourceChoiceBest,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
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
