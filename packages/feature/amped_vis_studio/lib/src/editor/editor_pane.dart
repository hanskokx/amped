import "package:amped_preset/amped_preset.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../model/backend.dart";
import "../model/controller.dart";
import "../model/session.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../theme/text.dart";
import "../ui/fields.dart";
import "../ui/menu.dart";
import "../ui/pressable.dart";
import "../ui/scope.dart";
import "../ui/tool_button.dart";
import "code_box.dart";

/// The editor: the name of the file, the buttons that act on the document as
/// a whole, the code, and a bar for what the studio says about it.
class EditorPane extends StatelessWidget {
  const EditorPane({required this.session, super.key});

  final StudioSession session;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.read(context);
    return _Outline(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FileBar(session: session),
          _ActionsBar(session: session),
          Expanded(child: _Code(session: session)),
          _Footer(session: session, controller: controller),
        ],
      ),
    );
  }
}

/// The editor's outline, which lights up while the code has the focus.
class _Outline extends StatefulWidget {
  const _Outline({required this.child});

  final Widget child;

  @override
  State<_Outline> createState() => _OutlineState();
}

class _OutlineState extends State<_Outline> {
  bool _within = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (on) => setState(() => _within = on),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.amped.code,
          border: Border.all(
            color: _within ? context.amped.accent : context.amped.line,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        // The outline doesn't clip, so that a toolbar button's label may
        // reach out of it; the code box clips itself.
        child: widget.child,
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code({required this.session});

  final StudioSession session;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    return CodeBox(
      key: ObjectKey(session),
      session: session,
      wrap: controller.wrapLines,
    );
  }
}

/// The bar across the top of the editor that names the file: what it is
/// called without its extension, which a tap turns into a field to rename it
/// in, and the extension, which stays.
class _FileBar extends StatefulWidget {
  const _FileBar({required this.session});

  final StudioSession session;

  @override
  State<_FileBar> createState() => _FileBarState();
}

class _FileBarState extends State<_FileBar> {
  final TextEditingController _field = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _focus
      ..addListener(() {
        if (!_focus.hasFocus && _editing) _finish(keep: true);
      })
      ..onKeyEvent = (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          _finish(keep: false);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      };
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _begin() {
    final document = widget.session.document;
    setState(() {
      _editing = true;
      _field.value = TextEditingValue(
        text: document.stem,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: document.stem.length,
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _finish({required bool keep}) {
    if (!_editing) return;
    setState(() => _editing = false);
    if (keep) widget.session.document.rename(_field.text);
  }

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    final session = widget.session;
    final document = session.document;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.amped.cardOverPageSolid,
        border: Border(bottom: BorderSide(color: context.amped.line)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([document, controller]),
        builder: (context, _) => Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          "assets/preset-file.png",
                          package: "amped_vis_studio",
                          width: 24,
                          height: 24,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: _editing
                              ? IntrinsicWidth(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 60,
                                    ),
                                    child: _NameField(
                                      controller: _field,
                                      focusNode: _focus,
                                      onSubmitted: () => _finish(keep: true),
                                    ),
                                  ),
                                )
                              : Pressable(
                                  onPressed: _begin,
                                  cursor: SystemMouseCursors.text,
                                  semanticLabel: "Rename the file",
                                  builder: (context, state) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: state.hovered || state.focused
                                          ? context.amped.controlHover
                                          : null,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      document.stem,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: AmpedText.rem(0.95).copyWith(
                                        decoration: TextDecoration.underline,
                                        decorationStyle:
                                            TextDecorationStyle.dashed,
                                        decorationColor:
                                            context.amped.accentSoftest,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                        Text(
                          ".${Preset.extension}",
                          style: AmpedText.rem(
                            0.95,
                            color: context.amped.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (controller.features.download) ...[
                    const SizedBox(width: 12),
                    ToolButton(
                      label: "Download",
                      icon: StudioIcon.download,
                      onPressed: () => controller.download(session),
                    ),
                  ],
                  if (controller.features.share) ...[
                    const SizedBox(width: 8),
                    ToolButton(
                      label: "Copy share link",
                      icon: StudioIcon.share,
                      onPressed: () => controller.share(session),
                    ),
                  ],
                  if (controller.features.openInApp) ...[
                    const SizedBox(width: 8),
                    ToolButton(
                      label: "Open in Amped",
                      icon: StudioIcon.open,
                      iconWidget: const _AmpedLogoLink(),
                      onPressed: () => controller.openInApp(session),
                    ),
                  ],
                  if (document.unsaved) ...[
                    const SizedBox(width: 12),
                    Text(
                      "• not saved",
                      style: AmpedText.rem(0.85, color: context.amped.hot),
                    ),
                  ],
                ],
              ),
            ),
            ToolButton(
              label: "Language reference",
              icon: StudioIcon.reference,
              atEnd: true,
              lit: controller.referenceOpen,
              onPressed: () =>
                  controller.setReference(open: !controller.referenceOpen),
            ),
            if (controller.features.expandable && controller.wide)
              ToolButton(
                label: controller.expanded ? "Collapse" : "Expand",
                icon: StudioIcon.expand,
                pressedIcon: StudioIcon.collapse,
                atEnd: true,
                lit: controller.expanded,
                onPressed: controller.toggleExpanded,
              ),
          ],
        ),
      ),
    );
  }
}

/// The field the file's name is typed in.
class _NameField extends StatelessWidget {
  const _NameField({
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: context.amped.control,
        border: Border.all(color: context.amped.accent),
        borderRadius: BorderRadius.circular(6),
      ),
      child: EditableText(
        controller: controller,
        focusNode: focusNode,
        style: AmpedText.rem(0.95, color: context.amped.text),
        cursorColor: context.amped.text,
        backgroundCursorColor: context.amped.muted,
        selectionColor: context.amped.selection,
        maxLines: 1,
        inputFormatters: [LengthLimitingTextInputFormatter(60)],
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: (_) => onSubmitted(),
      ),
    );
  }
}

/// The buttons that act on the document as a whole, at the head of the
/// editor.
class _ActionsBar extends StatefulWidget {
  const _ActionsBar({required this.session});

  final StudioSession session;

  @override
  State<_ActionsBar> createState() => _ActionsBarState();
}

class _ActionsBarState extends State<_ActionsBar> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final Object _group = Object();
  final ValueNotifier<double> _attach = ValueNotifier<double>(0);

  void _close() {
    if (_portal.isShowing) setState(_portal.hide);
  }

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    final session = widget.session;
    final document = session.document;
    final backend = controller.backend;
    final open = _portal.isShowing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.amped.cardOverPageSolid,
        border: Border(bottom: BorderSide(color: context.amped.line)),
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([document, session.history, controller]),
        builder: (context, _) => Row(
          children: [
            ToolButton(
              label: controller.features.saveLabel,
              icon: StudioIcon.save,
              lit: backend.canSave(document),
              onPressed: backend.canSave(document)
                  ? () => controller.save(session)
                  : null,
            ),
            ToolButton(
              label: "Undo",
              icon: StudioIcon.undo,
              onPressed: session.history.value.canUndo
                  ? session.history.undo
                  : null,
            ),
            ToolButton(
              label: "Redo",
              icon: StudioIcon.redo,
              onPressed: session.history.value.canRedo
                  ? session.history.redo
                  : null,
            ),
            ToolButton(
              label: "Format",
              icon: StudioIcon.format,
              onPressed: session.format,
            ),
            const Spacer(),
            ToolButton(
              label: controller.features.openLabel,
              icon: StudioIcon.open,
              atEnd: true,
              onPressed: controller.chooseFile,
            ),
            CompositedTransformTarget(
              link: _link,
              child: OverlayPortal(
                controller: _portal,
                overlayChildBuilder: (context) => CompositedTransformFollower(
                  link: _link,
                  targetAnchor: Alignment.bottomRight,
                  followerAnchor: Alignment.topRight,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: TapRegion(
                      groupId: _group,
                      onTapOutside: (_) => _close(),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 192),
                        child: IntrinsicWidth(
                          child: StudioMenuBox<StudioPresetItem>(
                            entries: _entries(controller),
                            flared: true,
                            attachWidth: _attach,
                            onClose: _close,
                            onSelected: (item) {
                              _close();
                              controller.openPreset(item);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                child: TapRegion(
                  groupId: _group,
                  child: ToolButton(
                    label: controller.features.presetsLabel,
                    icon: StudioIcon.presets,
                    atEnd: true,
                    held: open,
                    flared: true,
                    widthOut: _attach,
                    tapGroup: _group,
                    onPressed: open ? _close : () => setState(_portal.show),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<StudioMenuEntry<StudioPresetItem>> _entries(
    StudioController controller,
  ) {
    final document = controller.active?.document;
    return [
      for (final group in controller.backend.presets) ...[
        if (group.title != null) StudioMenuEntry.heading(group.title!),
        for (final item in group.items)
          StudioMenuEntry(
            value: item,
            label: item.name,
            radio: true,
            check: controller.backend.check(item, document),
          ),
      ],
    ];
  }
}

/// The bar under the code: whether it loads, and the wrapping of long lines.
class _Footer extends StatelessWidget {
  const _Footer({required this.session, required this.controller});

  final StudioSession session;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.amped.cardOverPageSolid,
        border: Border(top: BorderSide(color: context.amped.line)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: session,
              builder: (context, _) => Text(
                session.status,
                style: AmpedText.rem(
                  0.85,
                  color: switch (session.statusKind) {
                    StatusKind.normal => context.amped.muted,
                    StatusKind.warning => context.amped.hot,
                    StatusKind.failed => context.amped.bad,
                  },
                  weight: session.statusKind == StatusKind.failed
                      ? FontWeight.w700
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => StudioCheckbox(
              value: controller.wrapLines,
              onChanged: (on) => controller.setWrapLines(on),
              label: "Word wrap",
              style: AmpedText.rem(0.85, color: context.amped.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Amped logo with a small arrow at its corner, as a link out to the app.
class _AmpedLogoLink extends StatelessWidget {
  const _AmpedLogoLink();

  @override
  Widget build(BuildContext context) {
    // A tool button has 18 pixels for its picture; the logo and its arrow
    // reach past them into the button's padding.
    return SizedBox.square(
      dimension: 18,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -2,
            top: 0,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.asset(
                "assets/amped-logo.png",
                package: "amped_vis_studio",
                width: 17,
                height: 17,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
          Positioned(
            right: -4,
            bottom: -3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.amped.background,
                borderRadius: BorderRadius.circular(5),
              ),
              child: StudioIconView(
                StudioIcon.shortcutArrow,
                size: 11,
                color: context.amped.text,
                strokeWidth: 2.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
