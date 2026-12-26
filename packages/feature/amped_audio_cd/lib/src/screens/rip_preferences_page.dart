import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../generated/audio_cd_localizations.dart";
import "../rip/rip_template.dart";
import "../settings/rip_settings.dart";

/// The Disc ripping page of the Preferences dialog.
const PreferencesPage ripPage = PreferencesPage("discRipping");

/// The words for the quality [quality] stands for, as the rip window says them.
String describeQuality(AudioCdLocalizations l10n, Mp3Quality quality) =>
    quality.vbr
    ? l10n.ripQualityVariable(variableQualityName(l10n, quality.vbrQuality))
    : l10n.ripQualityConstant(quality.bitrate);

/// What a rip makes with [options], for the rip window: "an MP3 file
/// (variable bitrate, high)".
String describeFormat(AudioCdLocalizations l10n, RipOptions options) =>
    switch (options.format) {
      RipFormat.mp3 => l10n.ripSummaryMp3(
        describeQuality(l10n, options.quality),
      ),
      RipFormat.flac => l10n.ripSummaryFlac,
      RipFormat.wav => l10n.ripSummaryWav,
    };

/// The name of [format].
String formatName(AudioCdLocalizations l10n, RipFormat format) =>
    switch (format) {
      RipFormat.mp3 => l10n.ripFormatMp3,
      RipFormat.flac => l10n.ripFormatFlac,
      RipFormat.wav => l10n.ripFormatWav,
    };

String variableQualityName(AudioCdLocalizations l10n, int quality) =>
    switch (quality) {
      0 => l10n.ripVbrBest,
      2 => l10n.ripVbrHigh,
      4 => l10n.ripVbrStandard,
      _ => l10n.ripVbrSmall,
    };

String variableQualityDetail(AudioCdLocalizations l10n, int quality) =>
    switch (quality) {
      0 => l10n.ripVbrBestDetail,
      2 => l10n.ripVbrHighDetail,
      4 => l10n.ripVbrStandardDetail,
      _ => l10n.ripVbrSmallDetail,
    };

String _variableHint(AudioCdLocalizations l10n, int quality) =>
    switch (quality) {
      0 => l10n.ripVbrBestHint,
      2 => l10n.ripVbrHighHint,
      4 => l10n.ripVbrStandardHint,
      _ => l10n.ripVbrSmallHint,
    };

String _bitrateHint(AudioCdLocalizations l10n, int kbps) => switch (kbps) {
  128 => l10n.ripBitrate128Hint,
  160 => l10n.ripBitrate160Hint,
  192 => l10n.ripBitrate192Hint,
  256 => l10n.ripBitrate256Hint,
  _ => l10n.ripBitrate320Hint,
};

/// Every token of a name template with what it stands for.
/// The ready-made file name patterns, as (name, pattern).
List<(String, String)> ripPatterns(AudioCdLocalizations l10n) => [
  for (final (name, pattern) in [
    (l10n.ripPatternStandard, RipSettings.defaultTemplate),
    (l10n.ripPatternOneFolder, "{artist} - {album}/{track} - {title}.{type}"),
    (
      l10n.ripPatternCompilation,
      "{album}/{track} - {track artist} - {title}.{type}",
    ),
    (l10n.ripPatternNoFolders, "{artist} - {title}.{type}"),
  ])
    (name, platformPath(pattern)),
];

List<(String, String)> ripTokenLegend(AudioCdLocalizations l10n) => [
  for (final token in RipToken.values)
    (
      token.placeholder,
      switch (token) {
        RipToken.artist => l10n.ripTokenArtist,
        RipToken.album => l10n.ripTokenAlbum,
        RipToken.year => l10n.ripTokenYear,
        RipToken.track => l10n.ripTokenTrack,
        RipToken.title => l10n.ripTokenTitle,
        RipToken.trackArtist => l10n.ripTokenTrackArtist,
        RipToken.type => l10n.ripTokenType,
        RipToken.quality => l10n.ripTokenQuality,
      },
    ),
];

/// What the template of [settings] makes of a well-known track.
String _templateExample(RipSettings settings) => renderRipTemplate(
  settings.template,
  {
    RipToken.artist: "Miles Davis",
    RipToken.album: "Kind of Blue",
    RipToken.year: "1959",
    RipToken.track: "01",
    RipToken.title: "So What",
    RipToken.trackArtist: "Miles Davis",
    RipToken.type: settings.format.extension,
    RipToken.quality: settings.format.lossy ? settings.quality.label : null,
  },
).join("/");

/// The page's groups: the format, the MP3 quality (for MP3 only) and the
/// files, bound to [settings]. [chooseFolder] asks the user for a folder, and
/// answers null when they decline.
List<PreferenceGroup> ripPreferences({
  required RipSettings settings,
  required AudioCdLocalizations l10n,
  required Future<String?> Function() chooseFolder,
}) => [
  PreferenceGroup(
    id: "ripFormat",
    title: l10n.ripFormatGroup,
    icon: Icons.audio_file_outlined,
    items: [
      PreferenceSegmented<RipFormat>(
        id: "ripFormat",
        label: l10n.ripFormatLabel,
        subtitle: switch (settings.format) {
          RipFormat.mp3 => l10n.ripFormatMp3Hint,
          RipFormat.flac => l10n.ripFormatFlacHint,
          RipFormat.wav => l10n.ripFormatWavHint,
        },
        value: settings.format,
        values: RipFormat.values,
        pill: true,
        labelOf: (format) => formatName(l10n, format),
        onChanged: settings.setFormat,
      ),
    ],
  ),
  if (settings.format.lossy)
    PreferenceGroup(
      id: "ripQuality",
      title: l10n.ripQualityGroup,
      icon: Icons.tune,
      hint: l10n.ripQualityGroupHint,
      items: [
        PreferenceSegmented<bool>(
          id: "ripMode",
          label: l10n.ripModeLabel,
          subtitle: settings.vbr
              ? l10n.ripModeVariableHint
              : l10n.ripModeConstantHint,
          value: settings.vbr,
          values: const [true, false],
          pill: true,
          labelOf: (vbr) => vbr ? l10n.ripModeVariable : l10n.ripModeConstant,
          onChanged: settings.setVbr,
        ),
        if (settings.vbr)
          PreferenceSlider(
            id: "ripVbrQuality",
            label: l10n.ripQualityLabel,
            valueLabel: variableQualityName(l10n, settings.vbrQuality),
            stops: [
              for (final quality in RipSettings.vbrQualities.reversed)
                PreferenceStop(
                  label: variableQualityName(l10n, quality),
                  detail: variableQualityDetail(l10n, quality),
                  hint: _variableHint(l10n, quality),
                ),
            ],
            index: RipSettings.vbrQualities.reversed.toList().indexOf(
              settings.vbrQuality,
            ),
            onChanged: (index) => settings.setVbrQuality(
              RipSettings.vbrQualities.reversed.toList()[index],
            ),
          )
        else
          PreferenceSlider(
            id: "ripBitrate",
            label: l10n.ripConstantLabel,
            valueLabel: l10n.ripBitrate(settings.bitrate),
            stops: [
              for (final kbps in RipSettings.bitrates)
                PreferenceStop(
                  label: "$kbps",
                  detail: l10n.ripKbps,
                  hint: _bitrateHint(l10n, kbps),
                ),
            ],
            index: RipSettings.bitrates.indexOf(settings.bitrate),
            onChanged: (index) =>
                settings.setBitrate(RipSettings.bitrates[index]),
          ),
      ],
    ),
  PreferenceGroup(
    id: "ripFiles",
    title: l10n.ripFilesGroup,
    icon: Icons.folder_outlined,
    items: [
      PreferenceAction(
        id: "ripFolder",
        label: l10n.ripDefaultFolder,
        subtitle: settings.folder ?? l10n.ripDefaultFolderAsk,
        icon: Icons.folder_open_outlined,
        onPressed: () async {
          final folder = await chooseFolder();
          if (folder != null) await settings.setFolder(folder);
        },
      ),
      if (settings.folder != null)
        PreferenceAction(
          id: "ripFolderClear",
          label: l10n.ripDefaultFolderClear,
          icon: Icons.folder_off_outlined,
          onPressed: () => settings.setFolder(null),
        ),
      PreferenceText(
        id: "ripTemplate",
        label: l10n.ripTemplate,
        value: settings.templateText,
        placeholder: platformPath(RipSettings.defaultTemplate),
        subtitle: l10n.ripTemplateHint(
          platformPath(_templateExample(settings)),
          Platform.pathSeparator,
        ),
        legend: ripTokenLegend(l10n),
        presets: ripPatterns(l10n),
        ending: ".${RipToken.type.placeholder}",
        onChanged: settings.setTemplate,
      ),
      PreferenceToggle(
        id: "ripEmbedCover",
        label: l10n.ripEmbedCover,
        subtitle: l10n.ripEmbedCoverHint,
        icon: Icons.image_outlined,
        value: settings.embedCover,
        onChanged: settings.setEmbedCover,
      ),
      PreferenceToggle(
        id: "ripAddToLibrary",
        label: l10n.ripAddToLibrary,
        subtitle: l10n.ripAddToLibraryHint,
        icon: Icons.library_add_outlined,
        value: settings.addToLibrary,
        onChanged: settings.setAddToLibrary,
      ),
    ],
  ),
];

/// The Disc ripping page as the Preferences dialog lists it.
PreferencesPageSpec ripPageSpec({
  required RipSettings settings,
  required Future<String?> Function() chooseFolder,
}) => PreferencesPageSpec(
  page: ripPage,
  title: (localizations) => lookupAudioCdLocalizations(
    Locale(localizations.localeName.split("_").first),
  ).ripPrefsTitle,
  icon: Icons.album_outlined,
  builder: (context, {required active}) =>
      RipPreferencesPage(settings: settings, chooseFolder: chooseFolder),
);

/// Preferences > Disc ripping: the format of the files a disc is ripped to, the
/// quality of an MP3, where they go, what they are called and what goes into
/// them.
class RipPreferencesPage extends StatelessWidget {
  const RipPreferencesPage({
    required this.settings,
    required this.chooseFolder,
    super.key,
  });

  final RipSettings settings;
  final Future<String?> Function() chooseFolder;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = lookupAudioCdLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.album_outlined,
        title: l10n.ripPrefsTitle,
        hint: l10n.ripPrefsHint,
        groups: ripPreferences(
          settings: settings,
          l10n: l10n,
          chooseFolder: chooseFolder,
        ),
      ),
    );
  }
}
