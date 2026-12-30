import "package:amped_theme/amped_theme.dart";
import "package:cupertino_ui/cupertino_ui.dart"
    show
        CupertinoActivityIndicator,
        CupertinoIcons,
        CupertinoLinearActivityIndicator;
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/widgets.dart";
import "package:yaru/yaru.dart";

import "logged.dart";
import "platform_look.dart";
import "tabs.dart";

/// A [Card] in the platform's look. On Apple platforms it is a plain grouped
/// box: glass there is for controls and what floats over the content.
class PlatformCard extends StatelessWidget {
  const PlatformCard({
    required this.child,
    this.margin,
    this.clipBehavior = Clip.antiAlias,
    this.color,
    this.shape,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? margin;
  final Clip clipBehavior;
  final Color? color;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final palette = context.amped;
    final outer = margin ?? const EdgeInsets.all(4);
    final inner = Material(type: MaterialType.transparency, child: child);
    return switch (look) {
      PlatformLook.amped => Card(
        margin: margin,
        clipBehavior: clipBehavior,
        color: color,
        shape: shape,
        child: child,
      ),
      PlatformLook.material => Card.filled(
        margin: outer,
        clipBehavior: clipBehavior,
        color: color,
        shape:
            shape ??
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: child,
      ),
      PlatformLook.drawnGlass => Padding(
        padding: outer,
        child: Material(
          color:
              color ??
              (palette.brightness == Brightness.dark
                  ? const Color(0x0FFFFFFF)
                  : Colors.white),
          shape:
              shape ??
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: palette.line),
              ),
          clipBehavior: clipBehavior,
          child: child,
        ),
      ),
      PlatformLook.fluent => Padding(
        padding: outer,
        child: fluent.Card(padding: EdgeInsets.zero, child: inner),
      ),
      PlatformLook.yaru => Padding(
        padding: outer,
        child: YaruBorderContainer(
          clipBehavior: clipBehavior,
          color: color,
          child: inner,
        ),
      ),
    };
  }
}

/// A [CircularProgressIndicator] in the platform's look.
class PlatformProgressRing extends StatelessWidget {
  const PlatformProgressRing({
    this.value,
    this.strokeWidth,
    this.color,
    this.backgroundColor,
    super.key,
  });

  final double? value;
  final double? strokeWidth;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    return switch (look) {
      PlatformLook.fluent => fluent.ProgressRing(
        value: value == null ? null : value! * 100,
        strokeWidth: strokeWidth ?? 4,
        activeColor: color,
        backgroundColor: backgroundColor,
      ),
      PlatformLook.drawnGlass when value == null => CupertinoActivityIndicator(
        color: color,
      ),
      PlatformLook.drawnGlass => GlassProgressIndicator.circular(
        value: value,
        strokeWidth: strokeWidth ?? 2.5,
        color: color ?? Theme.of(context).colorScheme.primary,
        backgroundColor: backgroundColor ?? _track(context),
        useOwnLayer: true,
      ),
      PlatformLook.yaru => YaruCircularProgressIndicator(
        value: value,
        strokeWidth: strokeWidth,
        color: color,
        trackColor: backgroundColor,
      ),
      PlatformLook.material || PlatformLook.amped => CircularProgressIndicator(
        value: value,
        strokeWidth: strokeWidth,
        color: color,
        backgroundColor: backgroundColor,
        // The newest Material ring; the skinned windows keep their own.
        // ignore: deprecated_member_use
        year2023: look == PlatformLook.material ? false : null,
      ),
    };
  }
}

/// The unfilled part of Apple's indicators, which show on light and dark.
Color _track(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.24);

/// A [LinearProgressIndicator] in the platform's look.
class PlatformProgressBar extends StatelessWidget {
  const PlatformProgressBar({
    this.value,
    this.minHeight,
    this.color,
    this.backgroundColor,
    super.key,
  });

  final double? value;
  final double? minHeight;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    return switch (look) {
      PlatformLook.fluent => SizedBox(
        width: double.infinity,
        child: fluent.ProgressBar(
          value: value == null ? null : value! * 100,
          activeColor: color,
          backgroundColor: backgroundColor,
        ),
      ),
      // Apple's own bar shows how far; with no end to it, the glass one.
      PlatformLook.drawnGlass when value != null =>
        CupertinoLinearActivityIndicator(
          progress: value!.clamp(0, 1),
          height: minHeight ?? 4.5,
          color: color ?? Theme.of(context).colorScheme.primary,
        ),
      PlatformLook.drawnGlass => SizedBox(
        width: double.infinity,
        child: GlassProgressIndicator.linear(
          height: minHeight ?? 4.5,
          // It asks for 200 wide on its own, more than a row may have.
          minWidth: 0,
          color: color ?? Theme.of(context).colorScheme.primary,
          backgroundColor: backgroundColor ?? _track(context),
          useOwnLayer: true,
        ),
      ),
      PlatformLook.yaru => YaruLinearProgressIndicator(
        value: value,
        strokeWidth: minHeight,
        color: color,
        trackColor: backgroundColor,
      ),
      PlatformLook.material || PlatformLook.amped => LinearProgressIndicator(
        value: value,
        minHeight: minHeight,
        color: color,
        backgroundColor: backgroundColor,
        // ignore: deprecated_member_use
        year2023: look == PlatformLook.material ? false : null,
      ),
    };
  }
}

/// A [TabBar] in the platform's look: a segmented control on Apple platforms.
///
/// A [PlatformTab] that is not enabled is faded and cannot be picked here. A
/// page view that swipes can still reach it, so give one with a disabled tab
/// [NeverScrollableScrollPhysics].
class PlatformTabBar extends StatelessWidget implements PreferredSizeWidget {
  const PlatformTabBar({
    required this.tabs,
    this.controller,
    this.isScrollable = false,
    this.tabAlignment,
    super.key,
  });

  final List<Widget> tabs;
  final TabController? controller;
  final bool isScrollable;

  /// Where Material puts tabs that don't fill the bar.
  final TabAlignment? tabAlignment;

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);

  @override
  Widget build(BuildContext context) {
    final labels = [
      for (final tab in tabs)
        if (tab case Tab(:final String text))
          text
        else if (tab case Tab(child: Text(:final String data)))
          data,
    ];
    final enabled = [
      for (final tab in tabs) tab is! PlatformTab || tab.enabled,
    ];
    final look = PlatformLookScope.of(context);
    if ((look != PlatformLook.drawnGlass && look != PlatformLook.fluent) ||
        labels.length != tabs.length) {
      final tabController = controller ?? DefaultTabController.maybeOf(context);
      return TabBar(
        tabs: tabs,
        controller: controller,
        isScrollable: isScrollable,
        tabAlignment: tabAlignment,
        // TabBar cannot turn a tap down, so a tap on a disabled tab is undone.
        onTap: (index) {
          if (enabled[index] || tabController == null) return;
          tabController.index = tabController.previousIndex;
        },
      );
    }
    final tabController = controller ?? DefaultTabController.of(context);
    if (look == PlatformLook.fluent) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: ListenableBuilder(
          listenable: tabController,
          builder: (context, _) => Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final (index, label) in labels.indexed)
                fluent.ToggleButton(
                  checked: tabController.index == index,
                  onChanged: enabled[index]
                      ? (_) => tabController.animateTo(index)
                      : null,
                  child: Text(label),
                ),
            ],
          ),
        ),
      );
    }
    final style = TextStyle(
      fontFamily: PlatformLook.drawnGlass.fontFamily,
      fontSize: 13,
      color: context.amped.text,
    );
    return Padding(
      padding: const EdgeInsets.all(8),
      child: ListenableBuilder(
        listenable: tabController,
        builder: (context, _) => GlassSegmentedControl(
          segments: [
            for (final (index, label) in labels.indexed)
              GlassSegment(label: label, enabled: enabled[index]),
          ],
          selectedIndex: tabController.index,
          // A drag of the indicator can end on a disabled segment.
          onSegmentSelected: (index) {
            if (enabled[index]) tabController.animateTo(index);
          },
          indicatorColor: context.amped.accent.withValues(alpha: 0.35),
          selectedTextStyle: style.copyWith(fontWeight: FontWeight.w600),
          unselectedTextStyle: style,
          useOwnLayer: true,
        ),
      ),
    );
  }
}

/// An [ExpansionTile] in the platform's look.
class PlatformExpansionTile extends StatefulWidget {
  const PlatformExpansionTile({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.children = const [],
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.tilePadding,
    this.childrenPadding,
    this.dense,
    this.visualDensity,
    this.shape,
    this.collapsedShape,
    this.expandedCrossAxisAlignment,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final List<Widget> children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;
  final EdgeInsetsGeometry? tilePadding;
  final EdgeInsetsGeometry? childrenPadding;
  final bool? dense;
  final VisualDensity? visualDensity;
  final ShapeBorder? shape;
  final ShapeBorder? collapsedShape;
  final CrossAxisAlignment? expandedCrossAxisAlignment;

  @override
  State<PlatformExpansionTile> createState() => _PlatformExpansionTileState();
}

class _PlatformExpansionTileState extends State<PlatformExpansionTile> {
  late bool _open = widget.initiallyExpanded;

  /// The tile's handler, logged: opening it is a use even with no handler.
  ValueChanged<bool>? get _changed => widget.logName == null
      ? widget.onExpansionChanged
      : Logged.change(widget.logName, widget.onExpansionChanged ?? (_) {});

  void _set(bool open) {
    setState(() => _open = open);
    _changed?.call(open);
  }

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final body = Padding(
      padding: widget.childrenPadding ?? EdgeInsets.zero,
      child: Column(
        crossAxisAlignment:
            widget.expandedCrossAxisAlignment ?? CrossAxisAlignment.center,
        children: widget.children,
      ),
    );
    final header = ListTile(
      contentPadding: widget.tilePadding,
      dense: widget.dense,
      visualDensity: widget.visualDensity,
      title: widget.title,
      subtitle: widget.subtitle,
      leading: look == PlatformLook.drawnGlass
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                AnimatedRotation(
                  turns: _open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: const Icon(CupertinoIcons.chevron_right, size: 14),
                ),
                ?widget.leading,
              ],
            )
          : widget.leading,
      trailing: widget.trailing,
    );
    return switch (look) {
      PlatformLook.amped || PlatformLook.material => ExpansionTile(
        title: widget.title,
        subtitle: widget.subtitle,
        leading: widget.leading,
        trailing: widget.trailing,
        initiallyExpanded: widget.initiallyExpanded,
        onExpansionChanged: _changed,
        tilePadding: widget.tilePadding,
        childrenPadding: widget.childrenPadding,
        dense: widget.dense,
        visualDensity: widget.visualDensity,
        shape: widget.shape,
        collapsedShape: widget.collapsedShape,
        expandedCrossAxisAlignment: widget.expandedCrossAxisAlignment,
        children: widget.children,
      ),
      PlatformLook.drawnGlass => Column(
        children: [
          ListTileTheme.merge(
            minLeadingWidth: 14,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _set(!_open),
              child: IgnorePointer(
                ignoring: widget.trailing == null,
                child: header,
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 150),
            alignment: Alignment.topCenter,
            child: _open ? body : const SizedBox(width: double.infinity),
          ),
        ],
      ),
      PlatformLook.fluent => fluent.Expander(
        initiallyExpanded: widget.initiallyExpanded,
        onStateChanged: _changed,
        leading: widget.leading,
        header: widget.title,
        trailing: widget.trailing,
        content: Material(type: MaterialType.transparency, child: body),
      ),
      PlatformLook.yaru => YaruExpandable(
        isExpanded: widget.initiallyExpanded,
        onChange: _changed,
        // Yaru's row has no inset of its own, so it would touch a card's edge.
        header: Padding(
          padding:
              widget.tilePadding ?? const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              ?widget.leading,
              Expanded(child: widget.title),
              ?widget.trailing,
            ],
          ),
        ),
        child: body,
      ),
    };
  }
}
