import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../generated/audio_cd_localizations.dart";
import "../settings/rip_settings.dart";

/// The Disc ripping page of the Preferences dialog.
const PreferencesPage ripPage = PreferencesPage("discRipping");

/// The words for the quality [quality] stands for, as the rip window says them.
String describeQuality(AudioCdLocalizations l10n, Mp3Quality quality) =>
    quality.vbr
    ? l10n.ripQualityVariable(_variableName(l10n, quality.vbrQuality))
    : l10n.ripQualityConstant(quality.bitrate);

String _variableName(AudioCdLocalizations l10n, int quality) =>
    switch (quality) {
      0 => l10n.ripVbr0,
      2 => l10n.ripVbr2,
      4 => l10n.ripVbr4,
      _ => l10n.ripVbr6,
    };

/// The page's groups: the MP3 quality and what goes into the files, bound to
/// [settings].
List<PreferenceGroup> ripPreferences({
  required RipSettings settings,
  required AudioCdLocalizations l10n,
}) => [
  PreferenceGroup(
    id: "ripQuality",
    title: l10n.ripQualityGroup,
    icon: Icons.tune,
    hint: l10n.ripQualityGroupHint,
    items: [
      PreferenceChoice<bool>(
        id: "ripMode",
        label: l10n.ripModeLabel,
        value: settings.vbr,
        values: const [true, false],
        labelOf: (vbr) => vbr ? l10n.ripModeVariable : l10n.ripModeConstant,
        subtitleOf: (vbr) =>
            vbr ? l10n.ripModeVariableHint : l10n.ripModeConstantHint,
        onChanged: settings.setVbr,
      ),
      if (settings.vbr)
        PreferenceChoice<int>(
          id: "ripVbrQuality",
          label: l10n.ripVbrQualityLabel,
          value: settings.vbrQuality,
          values: RipSettings.vbrQualities,
          labelOf: (quality) => _variableName(l10n, quality),
          onChanged: settings.setVbrQuality,
        )
      else
        PreferenceChoice<int>(
          id: "ripBitrate",
          label: l10n.ripBitrateLabel,
          value: settings.bitrate,
          values: RipSettings.bitrates,
          labelOf: l10n.ripBitrate,
          subtitleOf: (kbps) => switch (kbps) {
            128 => l10n.ripBitrate128Hint,
            192 => l10n.ripBitrate192Hint,
            320 => l10n.ripBitrate320Hint,
            _ => null,
          },
          onChanged: settings.setBitrate,
        ),
    ],
  ),
  PreferenceGroup(
    id: "ripFiles",
    title: l10n.ripFilesGroup,
    icon: Icons.folder_outlined,
    items: [
      PreferenceToggle(
        id: "ripEmbedCover",
        label: l10n.ripEmbedCover,
        subtitle: l10n.ripEmbedCoverHint,
        icon: Icons.image_outlined,
        value: settings.embedCover,
        onChanged: settings.setEmbedCover,
      ),
    ],
  ),
];

/// The Disc ripping page as the Preferences dialog lists it.
PreferencesPageSpec ripPageSpec({required RipSettings settings}) =>
    PreferencesPageSpec(
      page: ripPage,
      title: (localizations) => lookupAudioCdLocalizations(
        Locale(localizations.localeName.split("_").first),
      ).ripPrefsTitle,
      icon: Icons.album_outlined,
      builder: (context, {required active}) =>
          RipPreferencesPage(settings: settings),
    );

/// Preferences > Disc ripping: the quality of the MP3 files a disc is ripped
/// to, and what goes into them.
class RipPreferencesPage extends StatelessWidget {
  const RipPreferencesPage({required this.settings, super.key});

  final RipSettings settings;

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
        groups: ripPreferences(settings: settings, l10n: l10n),
      ),
    );
  }
}
