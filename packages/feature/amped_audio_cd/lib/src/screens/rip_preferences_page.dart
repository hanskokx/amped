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
    ? l10n.ripQualityVariable(variableQualityName(l10n, quality.vbrQuality))
    : l10n.ripQualityConstant(quality.bitrate);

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
