import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

/// Where the Buy Me a Coffee button leads.
final buyMeACoffeeUrl = Uri.parse("https://buymeacoffee.com/amped.player");

/// The official Buy Me a Coffee button, drawn as its brand supplies it: a
/// yellow plate that reads the same on a light and a dark theme, so it is
/// never recolored. [onPressed] opens [buyMeACoffeeUrl].
class BuyMeACoffeeButton extends StatelessWidget {
  const BuyMeACoffeeButton({
    required this.onPressed,
    this.height = 44,
    super.key,
  });

  final VoidCallback onPressed;

  /// How high the button is drawn; its width follows the artwork.
  final double height;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).buyMeACoffee;
    return Semantics(
      button: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: PlatformTooltip(
        message: label,
        child: PlatformInkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(height / 6),
          child: SvgPicture.asset(
            "assets/bmc-button.svg",
            package: "amped_shared_ui",
            height: height,
          ),
        ),
      ),
    );
  }
}
