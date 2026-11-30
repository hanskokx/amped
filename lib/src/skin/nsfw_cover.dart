import "dart:async";
import "dart:math" as math;
import "dart:ui" as ui;

import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "nsfw_skins.dart";

/// The preview of an NSFW skin: [child] heavily blurred under an NSFW badge,
/// or as it is when the user turned blurring off. For a user under 18, and
/// until that is known, [child] is not built at all.
///
/// Fills the space it is given.
class NsfwCover extends StatefulWidget {
  const NsfwCover({
    required this.nsfw,
    required this.child,
    this.compact = false,
    this.explain = false,
    super.key,
  });

  final NsfwSkins nsfw;
  final Widget child;

  /// For the large preview, which says why it is blurred and offers to show
  /// NSFW skins, instead of wearing the badge.
  final bool explain;

  /// For a thumbnail, whose badge is the icon alone.
  final bool compact;

  @override
  State<NsfwCover> createState() => _NsfwCoverState();
}

class _NsfwCoverState extends State<NsfwCover> {
  /// The blur's radius as a share of the shorter side, and its minimum.
  static const _blurShare = 0.1;
  static const _minimumBlur = 8.0;

  @override
  void initState() {
    super.initState();
    unawaited(widget.nsfw.checkAge());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.nsfw,
    builder: (context, _) {
      final nsfw = widget.nsfw;
      final badge = Positioned(
        top: widget.compact ? 2 : 6,
        left: widget.compact ? 2 : 6,
        child: NsfwBadge(compact: widget.compact),
      );
      if (nsfw.withheld) return Stack(fit: StackFit.expand, children: [badge]);
      return LayoutBuilder(
        builder: (context, constraints) {
          final sigma = math.max(
            _minimumBlur,
            constraints.biggest.shortestSide * _blurShare,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(
                child: ImageFiltered(
                  enabled: nsfw.blur,
                  // Filtered from the first frame on, so the picture never
                  // shows sharp while it loads.
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: sigma,
                    sigmaY: sigma,
                    tileMode: TileMode.decal,
                  ),
                  child: widget.child,
                ),
              ),
              if (nsfw.blur)
                if (widget.explain) _NsfwNotice(onShow: nsfw.reveal) else badge,
            ],
          );
        },
      );
    },
  );
}

/// Why the large preview is blurred, over it, with a button to show NSFW
/// skins.
class _NsfwNotice extends StatelessWidget {
  const _NsfwNotice({required this.onShow});

  final VoidCallback onShow;

  /// The widths the text wraps between: a narrow preview wraps it narrower
  /// before it shrinks.
  static const _minimumWidth = 220.0;
  static const _maximumWidth = 300.0;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    const shadows = [Shadow(color: Colors.black87, blurRadius: 6)];
    const white = TextStyle(color: Colors.white, shadows: shadows);
    // Darkened, so the words read over a pale picture too.
    return ColoredBox(
      color: Colors.black45,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: LayoutBuilder(
          builder: (context, constraints) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: constraints.maxWidth.clamp(_minimumWidth, _maximumWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.visibility_off_outlined,
                    size: 40,
                    color: Colors.white,
                    shadows: shadows,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    localizations.nsfwFlaggedTitle,
                    textAlign: TextAlign.center,
                    style: white.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    localizations.nsfwFlaggedExplanation,
                    textAlign: TextAlign.center,
                    style: white.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: onShow,
                    child: Text(
                      localizations.nsfwShow,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    localizations.nsfwShowUntil,
                    textAlign: TextAlign.center,
                    style: white.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dark pill with a crossed-out eye and "NSFW".
class NsfwBadge extends StatelessWidget {
  const NsfwBadge({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).nsfwBadge;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: compact
              ? const EdgeInsets.all(3)
              : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.visibility_off_outlined,
                size: 14,
                color: Colors.white,
              ),
              if (!compact) ...[
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
