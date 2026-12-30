import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// Every command of the studio, in the order of the menus, with its name and
/// keys. Where two have the same key, the first that can run takes it.
enum StudioCommandId {
  // File
  newClassic,
  newModern,
  open,
  openFolder,
  closeTab,
  closeSkin,
  save,
  saveAll,
  convert,
  export,
  // Edit
  undo,
  redo,
  cut,
  copy,
  paste,
  delete,
  transform,
  find,
  findInFiles,
  toggleComment,
  rename,
  // Document
  placeImage,
  canvasSize,
  hueSaturation,
  replaceColor,
  showInXml,
  importImages,
  importStrip,
  makeAnimated,
  run,
  compile,
  format,
  compareSaved,
  goToFile,
  goToSymbol,
  goToLine,
  goToDefinition,
  findReferences,
  // Layer
  addLayer,
  duplicateLayer,
  removeLayer,
  renameLayer,
  group,
  ungroup,
  addMask,
  hideAllMask,
  revealSelectionMask,
  hideSelectionMask,
  maskFromTransparency,
  editMask,
  enableMask,
  linkMask,
  invertMask,
  clippingMask,
  layerStyle,
  copyLayerStyle,
  pasteLayerStyle,
  clearLayerStyle,
  revealAllVectorMask,
  hideAllVectorMask,
  addVectorMask,
  editVectorMask,
  rasterizeVectorMask,
  enableVectorMask,
  linkVectorMask,
  removeVectorMask,
  applyMask,
  removeMask,
  blendNormal,
  blendMultiply,
  blendScreen,
  blendOverlay,
  blendDarken,
  blendLighten,
  showLayer,
  lockLayer,
  layerUp,
  layerDown,
  mergeDown,
  flatten,
  // Select
  selectAll,
  deselect,
  invert,
  feather,
  // View
  zoomIn,
  zoomOut,
  zoomFit,
  grid,
  partMap,
  rulers,
  guides,
  snap,
  clearGuides,
  wrapLines,
  toggleGraphics,
  palette,
  // Window
  files,
  problems,
  console,
  search,
  colorPanel,
  propertiesPanel,
  layersPanel,
  picturePanel,
  reference,
  outline,
  debugger,
  cursors,
  previewPane,
  splitRight,
  splitDown,
  unsplit,
  // Help
  guide,
  // Listed by the command palette alone
  parameterHints,
  preview,
  consoleTab,
  referenceTab,
  editWindows;

  String label(SkinStudioLocalizations l10n) => switch (this) {
    newClassic => l10n.skinStudioWelcomeNewClassic,
    newModern => l10n.skinStudioWelcomeNewModern,
    open => l10n.skinStudioOpen,
    openFolder => l10n.skinStudioOpenFolderCommand,
    closeTab => l10n.skinStudioCloseTabCommand,
    closeSkin => l10n.skinStudioCloseSkin,
    save => l10n.skinStudioSave,
    saveAll => l10n.skinStudioSaveAll,
    convert => l10n.skinStudioConvertCommand,
    export => l10n.skinStudioExportCommand,
    undo => l10n.skinStudioUndo,
    redo => l10n.skinStudioRedo,
    cut => l10n.skinStudioCut,
    copy => l10n.skinStudioCopyFile,
    paste => l10n.skinStudioPaste,
    delete => l10n.skinStudioDelete,
    transform => l10n.skinStudioFreeTransform,
    find => l10n.skinStudioFindCommand,
    findInFiles => l10n.skinStudioFindInFilesCommand,
    toggleComment => l10n.skinStudioToggleComment,
    rename => l10n.skinStudioRenameSymbol,
    canvasSize => l10n.skinStudioCanvasSizeCommand,
    hueSaturation => l10n.skinStudioHueSaturationCommand,
    replaceColor => l10n.skinStudioReplaceColorCommand,
    showInXml => l10n.skinStudioShowInXml,
    placeImage => l10n.skinStudioPlaceImage,
    importImages => l10n.skinStudioImportImagesCommand,
    importStrip => l10n.skinStudioImportStripCommand,
    makeAnimated => l10n.skinStudioMakeAnimated,
    run => l10n.skinStudioRun,
    compile => l10n.skinStudioCompile,
    format => l10n.skinStudioFormat,
    compareSaved => l10n.skinStudioCompareSaved,
    goToFile => l10n.skinStudioGoToFile,
    goToSymbol => l10n.skinStudioGoToSymbol,
    goToLine => l10n.skinStudioGoToLine,
    goToDefinition => l10n.skinStudioGoToDefinition,
    findReferences => l10n.skinStudioFindReferences,
    addLayer => l10n.skinStudioNewLayer,
    duplicateLayer => l10n.skinStudioDuplicateLayer,
    removeLayer => l10n.skinStudioRemoveLayer,
    renameLayer => l10n.skinStudioRenameLayerCommand,
    group => l10n.skinStudioGroupLayers,
    ungroup => l10n.skinStudioUngroup,
    addMask => l10n.skinStudioRevealAll,
    hideAllMask => l10n.skinStudioHideAll,
    revealSelectionMask => l10n.skinStudioRevealSelection,
    hideSelectionMask => l10n.skinStudioHideSelection,
    maskFromTransparency => l10n.skinStudioFromTransparency,
    editMask => l10n.skinStudioEditMask,
    enableMask => l10n.skinStudioMaskEnabled,
    linkMask => l10n.skinStudioMaskLinked,
    invertMask => l10n.skinStudioInvertMask,
    clippingMask => l10n.skinStudioCreateClipping,
    layerStyle => l10n.skinStudioLayerStyleCommand,
    copyLayerStyle => l10n.skinStudioCopyStyle,
    pasteLayerStyle => l10n.skinStudioPasteStyle,
    clearLayerStyle => l10n.skinStudioClearStyle,
    addVectorMask => l10n.skinStudioPathMask,
    editVectorMask => l10n.skinStudioEditVectorMask,
    revealAllVectorMask => l10n.skinStudioVectorRevealAll,
    hideAllVectorMask => l10n.skinStudioVectorHideAll,
    rasterizeVectorMask => l10n.skinStudioRasterizeVectorMask,
    enableVectorMask => l10n.skinStudioMaskEnabled,
    linkVectorMask => l10n.skinStudioMaskLinked,
    removeVectorMask => l10n.skinStudioDeleteVectorMask,
    applyMask => l10n.skinStudioApplyMask,
    removeMask => l10n.skinStudioRemoveMask,
    blendNormal => l10n.skinStudioBlendNamed(l10n.skinStudioBlendNormal),
    blendMultiply => l10n.skinStudioBlendNamed(l10n.skinStudioBlendMultiply),
    blendScreen => l10n.skinStudioBlendNamed(l10n.skinStudioBlendScreen),
    blendOverlay => l10n.skinStudioBlendNamed(l10n.skinStudioBlendOverlay),
    blendDarken => l10n.skinStudioBlendNamed(l10n.skinStudioBlendDarken),
    blendLighten => l10n.skinStudioBlendNamed(l10n.skinStudioBlendLighten),
    showLayer => l10n.skinStudioShowLayer,
    lockLayer => l10n.skinStudioLockLayer,
    layerUp => l10n.skinStudioLayerUp,
    layerDown => l10n.skinStudioLayerDown,
    mergeDown => l10n.skinStudioMergeDown,
    flatten => l10n.skinStudioFlatten,
    selectAll => l10n.skinStudioSelectAll,
    deselect => l10n.skinStudioDeselect,
    invert => l10n.skinStudioInvertSelection,
    feather => l10n.skinStudioFeatherCommand,
    zoomIn => l10n.skinStudioZoomIn,
    zoomOut => l10n.skinStudioZoomOut,
    zoomFit => l10n.skinStudioZoomFit,
    grid => l10n.skinStudioGrid,
    partMap => l10n.skinStudioPartMap,
    rulers => l10n.skinStudioRulers,
    guides => l10n.skinStudioGuides,
    snap => l10n.skinStudioSnapToGuides,
    clearGuides => l10n.skinStudioClearGuides,
    wrapLines => l10n.skinStudioWrapLines,
    toggleGraphics => l10n.skinStudioToggleGraphics,
    palette => l10n.skinStudioCommandPaletteCommand,
    files => l10n.skinStudioFiles,
    problems => l10n.skinStudioProblems,
    console => l10n.skinStudioConsole,
    search => l10n.skinStudioSearchTab,
    colorPanel => l10n.skinStudioColor,
    propertiesPanel => l10n.skinStudioProperties,
    layersPanel => l10n.skinStudioLayers,
    picturePanel => l10n.skinStudioPicturePreview,
    reference => l10n.skinStudioReference,
    outline => l10n.skinStudioOutline,
    debugger => l10n.skinStudioDebugger,
    cursors => l10n.skinStudioCursors,
    previewPane => l10n.skinStudioSkinPreview,
    splitRight => l10n.skinStudioSplitRight,
    splitDown => l10n.skinStudioSplitDown,
    unsplit => l10n.skinStudioUnsplit,
    guide => l10n.skinStudioStudioGuide,
    parameterHints => l10n.skinStudioParameterHints,
    preview => l10n.skinStudioPreview,
    consoleTab => l10n.skinStudioOpenInTabNamed(l10n.skinStudioConsole),
    referenceTab => l10n.skinStudioOpenInTabNamed(l10n.skinStudioReference),
    editWindows => l10n.skinStudioEditWindows,
  };

  /// Every key that runs it, with Ctrl and with Cmd; the first is shown.
  List<SingleActivator> get keys => switch (this) {
    newClassic => _mod(LogicalKeyboardKey.keyN),
    open => _mod(LogicalKeyboardKey.keyO),
    closeTab => _mod(LogicalKeyboardKey.keyW),
    save => _mod(LogicalKeyboardKey.keyS),
    saveAll => _mod(LogicalKeyboardKey.keyS, alt: true),
    export => _mod(LogicalKeyboardKey.keyE, alt: true),
    undo => _mod(LogicalKeyboardKey.keyZ),
    redo => _mod(LogicalKeyboardKey.keyZ, shift: true),
    cut => _mod(LogicalKeyboardKey.keyX),
    copy => _mod(LogicalKeyboardKey.keyC),
    paste => _mod(LogicalKeyboardKey.keyV),
    transform || goToSymbol => _mod(LogicalKeyboardKey.keyT),
    find => _mod(LogicalKeyboardKey.keyF),
    findInFiles => [
      ..._mod(LogicalKeyboardKey.keyF, shift: true),
      ..._mod(LogicalKeyboardKey.keyH, shift: true),
    ],
    toggleComment => _mod(LogicalKeyboardKey.slash),
    rename => const [SingleActivator(LogicalKeyboardKey.f2)],
    canvasSize => _mod(LogicalKeyboardKey.keyC, alt: true),
    hueSaturation => _mod(LogicalKeyboardKey.keyU),
    compile => [
      ..._mod(LogicalKeyboardKey.keyB, shift: true),
      ..._mod(LogicalKeyboardKey.keyB),
    ],
    format => const [
      SingleActivator(LogicalKeyboardKey.keyF, shift: true, alt: true),
    ],
    goToFile => _mod(LogicalKeyboardKey.keyP),
    goToLine => const [
      SingleActivator(LogicalKeyboardKey.keyG, control: true),
    ],
    goToDefinition => const [SingleActivator(LogicalKeyboardKey.f12)],
    findReferences => const [
      SingleActivator(LogicalKeyboardKey.f12, shift: true),
    ],
    addLayer => _mod(LogicalKeyboardKey.keyN, shift: true),
    duplicateLayer => _mod(LogicalKeyboardKey.keyJ),
    group => _mod(LogicalKeyboardKey.keyG),
    clippingMask => _mod(LogicalKeyboardKey.keyG, alt: true),
    invertMask => _mod(LogicalKeyboardKey.keyI),
    mergeDown => _mod(LogicalKeyboardKey.keyE),
    flatten => _mod(LogicalKeyboardKey.keyE, shift: true),
    selectAll => _mod(LogicalKeyboardKey.keyA),
    deselect => _mod(LogicalKeyboardKey.keyD),
    invert => _mod(LogicalKeyboardKey.keyI, shift: true),
    zoomIn => [
      ..._mod(LogicalKeyboardKey.equal),
      ..._mod(LogicalKeyboardKey.equal, shift: true),
      ..._mod(LogicalKeyboardKey.numpadAdd),
    ],
    zoomOut => [
      ..._mod(LogicalKeyboardKey.minus),
      ..._mod(LogicalKeyboardKey.numpadSubtract),
    ],
    zoomFit => _mod(LogicalKeyboardKey.digit0),
    rulers => _mod(LogicalKeyboardKey.keyR),
    guides => _mod(LogicalKeyboardKey.semicolon),
    toggleGraphics => _mod(LogicalKeyboardKey.keyG, shift: true),
    palette => _mod(LogicalKeyboardKey.keyP, shift: true),
    outline => _mod(LogicalKeyboardKey.keyO, shift: true),
    parameterHints => const [
      SingleActivator(LogicalKeyboardKey.space, control: true, shift: true),
    ],
    _ => const [],
  };

  static List<SingleActivator> _mod(
    LogicalKeyboardKey key, {
    bool shift = false,
    bool alt = false,
  }) => [
    SingleActivator(key, control: true, shift: shift, alt: alt),
    SingleActivator(key, meta: true, shift: shift, alt: alt),
  ];

  /// The key a menu on [platform] shows.
  SingleActivator? shownKey(TargetPlatform platform) {
    final all = keys;
    if (all.isEmpty) return null;
    final apple =
        platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;
    if (apple) {
      for (final key in all) {
        if (key.meta) return key;
      }
    }
    return all.first;
  }

  /// The key shown on [platform] as words, for where no menu draws it.
  String? keyText(TargetPlatform platform, MaterialLocalizations words) {
    final key = shownKey(platform);
    if (key == null) return null;
    final apple =
        platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;
    final name = key.trigger.keyLabel;
    if (apple) {
      return [
        if (key.control) "⌃",
        if (key.alt) "⌥",
        if (key.shift) "⇧",
        if (key.meta) "⌘",
        name,
      ].join();
    }
    return [
      if (key.control) words.keyboardKeyControl,
      if (key.shift) words.keyboardKeyShift,
      if (key.alt) words.keyboardKeyAlt,
      name,
    ].join("+");
  }

  /// Whether it works on a picture, so that its key is left alone while
  /// someone types.
  bool get ofPicture => switch (this) {
    transform ||
    canvasSize ||
    hueSaturation ||
    replaceColor ||
    addLayer ||
    duplicateLayer ||
    removeLayer ||
    renameLayer ||
    group ||
    ungroup ||
    addMask ||
    hideAllMask ||
    revealSelectionMask ||
    hideSelectionMask ||
    maskFromTransparency ||
    editMask ||
    enableMask ||
    linkMask ||
    invertMask ||
    clippingMask ||
    layerStyle ||
    copyLayerStyle ||
    pasteLayerStyle ||
    clearLayerStyle ||
    revealAllVectorMask ||
    hideAllVectorMask ||
    rasterizeVectorMask ||
    addVectorMask ||
    editVectorMask ||
    enableVectorMask ||
    linkVectorMask ||
    removeVectorMask ||
    applyMask ||
    removeMask ||
    blendNormal ||
    blendMultiply ||
    blendScreen ||
    blendOverlay ||
    blendDarken ||
    blendLighten ||
    showLayer ||
    lockLayer ||
    layerUp ||
    layerDown ||
    mergeDown ||
    flatten ||
    deselect ||
    invert ||
    feather ||
    zoomIn ||
    zoomOut ||
    zoomFit ||
    grid ||
    partMap ||
    rulers ||
    guides ||
    snap ||
    clearGuides => true,
    _ => false,
  };

  /// Whether a text field does it to its own text while someone types.
  bool get ofText => switch (this) {
    undo || redo || cut || copy || paste || delete || selectAll => true,
    _ => false,
  };
}
