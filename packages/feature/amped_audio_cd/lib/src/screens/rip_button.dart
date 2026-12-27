import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/audio_cd_localizations.dart";
import "../settings/rip_settings.dart";
import "rip_preferences_page.dart";

/// The Rip Disc button, with an arrow that opens the options of the rip: the
/// ones of Preferences > Optical Discs, seeded from them, which can be changed
/// for this rip without changing the preferences. The options last until the
/// button is pressed, or until the preferences change.
class RipButton extends StatelessWidget {
  const RipButton({required this.settings, required this.onRip, super.key});

  final RipSettings settings;

  /// Rip the disc, with these options.
  final void Function(RipOptions options) onRip;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    delegates: const [AudioCdLocalizations.delegate],
    child: _RipButtonBody(settings: settings, onRip: onRip),
  );
}

class _RipButtonBody extends StatefulWidget {
  const _RipButtonBody({required this.settings, required this.onRip});

  final RipSettings settings;
  final void Function(RipOptions options) onRip;

  @override
  State<_RipButtonBody> createState() => _RipButtonBodyState();
}

class _RipButtonBodyState extends State<_RipButtonBody> {
  /// What was changed for the next rip; null for the preferences as they are.
  RipOptions? _draft;

  RipOptions get _options => _draft ?? widget.settings.options;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_settingsChanged);
  }

  @override
  void didUpdateWidget(_RipButtonBody old) {
    super.didUpdateWidget(old);
    if (old.settings != widget.settings) {
      old.settings.removeListener(_settingsChanged);
      widget.settings.addListener(_settingsChanged);
      _draft = null;
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_settingsChanged);
    super.dispose();
  }

  void _settingsChanged() => setState(() => _draft = null);

  void _change(RipOptions options) => setState(() => _draft = options);

  void _rip() {
    final options = _options;
    setState(() => _draft = null);
    widget.onRip(options);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AudioCdLocalizations.of(context);
    final options = _options;
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PlatformFilledButton.icon(
          style: FilledButton.styleFrom(
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadiusDirectional.horizontal(
                start: Radius.circular(20),
              ),
            ),
          ),
          onPressed: _rip,
          icon: const PlatformGlyph(Icons.album, size: 18),
          label: Text(l10n.ripButton),
        ),
        const SizedBox(width: 1),
        PlatformMenuAnchor(
          menuChildren: [
            _MenuHeading(l10n.ripFormatLabel),
            for (final format in RipFormat.values)
              PlatformRadioMenuButton<RipFormat>(
                value: format,
                groupValue: options.format,
                onChanged: (value) => _change(options.copyWith(format: value)),
                closeOnActivate: false,
                child: Text(formatName(l10n, format)),
              ),
            if (options.format.lossy) ...[
              const PlatformDivider(height: 1),
              _MenuHeading(l10n.ripModeLabel),
              PlatformRadioMenuButton<bool>(
                value: true,
                groupValue: options.vbr,
                onChanged: (vbr) => _change(options.copyWith(vbr: vbr)),
                closeOnActivate: false,
                child: Text(l10n.ripModeVariable),
              ),
              PlatformRadioMenuButton<bool>(
                value: false,
                groupValue: options.vbr,
                onChanged: (vbr) => _change(options.copyWith(vbr: vbr)),
                closeOnActivate: false,
                child: Text(l10n.ripModeConstant),
              ),
              const PlatformDivider(height: 1),
              _MenuHeading(
                options.vbr ? l10n.ripQualityLabel : l10n.ripConstantLabel,
              ),
              if (options.vbr)
                for (final quality in RipSettings.vbrQualities.reversed)
                  PlatformRadioMenuButton<int>(
                    value: quality,
                    groupValue: options.vbrQuality,
                    onChanged: (value) =>
                        _change(options.copyWith(vbrQuality: value)),
                    closeOnActivate: false,
                    child: Text(
                      "${variableQualityName(l10n, quality)} "
                      "(${variableQualityDetail(l10n, quality)})",
                    ),
                  )
              else
                for (final kbps in RipSettings.bitrates)
                  PlatformRadioMenuButton<int>(
                    value: kbps,
                    groupValue: options.bitrate,
                    onChanged: (value) =>
                        _change(options.copyWith(bitrate: value)),
                    closeOnActivate: false,
                    child: Text(l10n.ripBitrate(kbps)),
                  ),
            ],
            const PlatformDivider(height: 1),
            PlatformCheckboxMenuButton(
              value: options.embedCover,
              closeOnActivate: false,
              onChanged: (value) =>
                  _change(options.copyWith(embedCover: value ?? false)),
              child: Text(l10n.ripEmbedCover),
            ),
            PlatformCheckboxMenuButton(
              value: options.addToLibrary,
              closeOnActivate: false,
              onChanged: (value) =>
                  _change(options.copyWith(addToLibrary: value ?? false)),
              child: Text(l10n.ripAddToLibrary),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(
                  l10n.ripOptionsNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.hintColor,
                  ),
                ),
              ),
            ),
          ],
          builder: (context, controller, _) => PlatformFilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(32, 40),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadiusDirectional.horizontal(
                  end: Radius.circular(20),
                ),
              ),
            ),
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: PlatformTooltip(
              message: l10n.ripButtonOptions,
              child: const PlatformGlyph(Icons.arrow_drop_down, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuHeading extends StatelessWidget {
  const _MenuHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.labelMedium),
  );
}
