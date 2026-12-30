// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'skin_studio_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SkinStudioLocalizationsEn extends SkinStudioLocalizations {
  SkinStudioLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get skinStudioFiles => 'Files';

  @override
  String get skinStudioProblems => 'Problems';

  @override
  String get skinStudioNoProblems => 'No problems';

  @override
  String skinStudioProblemPlace(String path, int line) {
    return '$path, line $line';
  }

  @override
  String get skinStudioWarning => 'Warning';

  @override
  String get skinStudioReference => 'Reference';

  @override
  String get skinStudioSearchReference => 'Search the reference';

  @override
  String get skinStudioEvents => 'Events';

  @override
  String get skinStudioFunctions => 'Functions';

  @override
  String skinStudioExtends(String parent) {
    return 'extends $parent';
  }

  @override
  String get skinStudioNoReferenceMatches =>
      'Nothing in the reference matches.';

  @override
  String get skinStudioGuides => 'Guides';

  @override
  String get skinStudioClasses => 'Classes';

  @override
  String get skinStudioAllClasses => 'All classes';

  @override
  String get skinStudioAllGuides => 'All guides';

  @override
  String get skinStudioOutline => 'Outline';

  @override
  String get skinStudioNoOutline => 'Nothing is declared here.';

  @override
  String get skinStudioCommandHint => 'Type a command';

  @override
  String get skinStudioGoToFile => 'Go to file';

  @override
  String get skinStudioGoToSymbol => 'Go to symbol';

  @override
  String get skinStudioGoToDefinition => 'Go to definition';

  @override
  String get skinStudioFindReferences => 'Find references';

  @override
  String get skinStudioParameterHints => 'Parameter hints';

  @override
  String get skinStudioToggleComment => 'Toggle comment';

  @override
  String get skinStudioCloseReferences => 'Close references';

  @override
  String skinStudioReferenceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count references',
      one: '1 reference',
      zero: 'No references',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioShowWindow => 'Show the window';

  @override
  String get skinStudioShowInXml => 'Show in XML';

  @override
  String get skinStudioWindowView => 'The window the bitmap builds';

  @override
  String get skinStudioSave => 'Save';

  @override
  String get skinStudioCompile => 'Compile';

  @override
  String get skinStudioWrapLines => 'Wrap lines';

  @override
  String get skinStudioFormat => 'Format';

  @override
  String get skinStudioExport => 'Export as skin';

  @override
  String skinStudioCompiled(String file) {
    return 'Compiled $file';
  }

  @override
  String skinStudioCompileFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errors',
      one: '1 error',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioNotAScript => 'Open a Maki script (.m) to compile it.';

  @override
  String get skinStudioUnsaved => 'Unsaved changes';

  @override
  String skinStudioCloseTab(String name) {
    return 'Close $name';
  }

  @override
  String get skinStudioKindClassic => 'Classic skin';

  @override
  String get skinStudioKindModern => 'Modern skin';

  @override
  String get skinStudioNothingOpen => 'Choose a file from the list to open it.';

  @override
  String get skinStudioCannotShow => 'This file can\'t be shown here.';

  @override
  String skinStudioImageSize(int width, int height) {
    return '$width × $height pixels';
  }

  @override
  String get skinStudioEditor => 'Code editor';

  @override
  String get skinStudioSuggestions => 'Suggestions';

  @override
  String get skinStudioOpen => 'Open...';

  @override
  String get skinStudioNew => 'New';

  @override
  String get skinStudioSplitRight => 'Split side by side';

  @override
  String get skinStudioSplitDown => 'Split top and bottom';

  @override
  String get skinStudioUnsplit => 'Close the split';

  @override
  String get skinStudioResizeSplit => 'Resize the split';

  @override
  String get skinStudioLeaveTitle => 'Save your changes?';

  @override
  String skinStudioLeaveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files have changes that aren’t saved.',
      one: '1 file has changes that aren’t saved.',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioDontSave => 'Don’t save';

  @override
  String get skinStudioCancel => 'Cancel';

  @override
  String get skinStudioPreview => 'Preview';

  @override
  String get skinStudioStopPreview => 'Stop preview';

  @override
  String get skinStudioConsole => 'Console';

  @override
  String get skinStudioClearConsole => 'Clear';

  @override
  String get skinStudioConsoleEmpty => 'Nothing reported yet';

  @override
  String get skinStudioRun => 'Run';

  @override
  String get skinStudioStopRun => 'Stop';

  @override
  String skinStudioRunStarted(String file) {
    return 'Running $file';
  }

  @override
  String get skinStudioRunStopped => 'Script stopped';

  @override
  String skinStudioRunFailed(String reason) {
    return 'The script couldn\'t be run: $reason';
  }

  @override
  String get skinStudioSaveAll => 'Save all';

  @override
  String skinStudioCloseFileTitle(String name) {
    return 'Save changes to $name?';
  }

  @override
  String get skinStudioCloseFileBody =>
      'Your changes will be lost if you don\'t save them.';

  @override
  String get skinStudioUseRegex => 'Use regular expression';

  @override
  String get skinStudioBadRegex => 'That isn\'t a valid regular expression';

  @override
  String get skinStudioPreviewStarted => 'Preview started';

  @override
  String get skinStudioPreviewStopped => 'Preview stopped';

  @override
  String get skinStudioToolPencil => 'Pencil';

  @override
  String get skinStudioToolEraser => 'Eraser';

  @override
  String get skinStudioToolFill => 'Fill';

  @override
  String get skinStudioToolPicker => 'Pick color';

  @override
  String get skinStudioToolSelect => 'Select';

  @override
  String get skinStudioUndo => 'Undo';

  @override
  String get skinStudioRedo => 'Redo';

  @override
  String get skinStudioCopy => 'Copy selection';

  @override
  String get skinStudioPaste => 'Paste';

  @override
  String get skinStudioZoomIn => 'Zoom in';

  @override
  String get skinStudioZoomOut => 'Zoom out';

  @override
  String get skinStudioGrid => 'Pixel grid';

  @override
  String get skinStudioPartMap => 'Part map';

  @override
  String get skinStudioRulers => 'Rulers';

  @override
  String get skinStudioClearGuides => 'Clear guides';

  @override
  String get skinStudioRulerTop => 'Top ruler';

  @override
  String get skinStudioRulerLeft => 'Left ruler';

  @override
  String get skinStudioSnapToGuides => 'Snap to guides';

  @override
  String get skinStudioCanvasSize => 'Canvas size';

  @override
  String get skinStudioCanvasWidth => 'Width';

  @override
  String get skinStudioCanvasHeight => 'Height';

  @override
  String get skinStudioAnchorTop => 'Top';

  @override
  String get skinStudioAnchorMiddle => 'Middle';

  @override
  String get skinStudioAnchorBottom => 'Bottom';

  @override
  String get skinStudioAnchorLeft => 'left';

  @override
  String get skinStudioAnchorCenter => 'center';

  @override
  String get skinStudioAnchorRight => 'right';

  @override
  String skinStudioAnchor(String row, String column) {
    return 'Pin $row $column';
  }

  @override
  String get skinStudioTransparent => 'Transparent';

  @override
  String get skinStudioCopyColor => 'Copy the color';

  @override
  String get skinStudioPasteColor => 'Paste a color';

  @override
  String get skinStudioMySwatches => 'My swatches';

  @override
  String get skinStudioAddSwatch => 'Add to my swatches';

  @override
  String get skinStudioRemoveSwatch => 'Remove swatch';

  @override
  String get skinStudioToolSelectEllipse => 'Elliptical selection';

  @override
  String get skinStudioToolLasso => 'Lasso';

  @override
  String get skinStudioToolWand => 'Magic wand';

  @override
  String skinStudioBrushSize(int size) {
    return '$size px';
  }

  @override
  String skinStudioHardness(int percent) {
    return '$percent% hard';
  }

  @override
  String get skinStudioSofterBrush => 'Softer brush';

  @override
  String get skinStudioHarderBrush => 'Harder brush';

  @override
  String get skinStudioSmallerBrush => 'Smaller brush';

  @override
  String get skinStudioLargerBrush => 'Larger brush';

  @override
  String get skinStudioRoundBrush => 'Round brush';

  @override
  String skinStudioTolerance(int amount) {
    return 'Tolerance $amount';
  }

  @override
  String get skinStudioLessTolerance => 'Less tolerance';

  @override
  String get skinStudioMoreTolerance => 'More tolerance';

  @override
  String get skinStudioContiguous => 'Joined pixels only';

  @override
  String get skinStudioToolMove => 'Selection';

  @override
  String get skinStudioToolDirect => 'Direct selection';

  @override
  String get skinStudioToolGradient => 'Gradient';

  @override
  String skinStudioCornerRadius(int pixels) {
    return 'Radius $pixels';
  }

  @override
  String get skinStudioLessRounded => 'Sharper corners';

  @override
  String get skinStudioMoreRounded => 'Rounder corners';

  @override
  String get skinStudioRadialGradient => 'Radial gradient';

  @override
  String get skinStudioGroupLayer => 'Put in a new group';

  @override
  String get skinStudioUngroupLayer => 'Take out of the group';

  @override
  String skinStudioGroupName(int number) {
    return 'Group $number';
  }

  @override
  String get skinStudioHideGroup => 'Hide group';

  @override
  String get skinStudioShowGroup => 'Show group';

  @override
  String get skinStudioCollapseGroup => 'Collapse group';

  @override
  String get skinStudioExpandGroup => 'Expand group';

  @override
  String get skinStudioAddMask => 'Add a layer mask';

  @override
  String get skinStudioRemoveMask => 'Remove the mask';

  @override
  String get skinStudioApplyMask => 'Apply the mask';

  @override
  String get skinStudioEditMask => 'Draw on the mask';

  @override
  String get skinStudioGradientLayer => 'Gradient';

  @override
  String skinStudioSheetSize(String name, int width, int height) {
    return '$name.bmp, $width × $height';
  }

  @override
  String skinStudioSheetPicture(String name) {
    return 'The pieces of $name.bmp';
  }

  @override
  String skinStudioSpritePlace(int x, int y, int width, int height) {
    return '$x, $y · $width × $height';
  }

  @override
  String get skinStudioHexColor => 'Hex color';

  @override
  String get skinStudioCanvas => 'Drawing area';

  @override
  String get skinStudioToggleGraphics => 'Switch between graphics and code';

  @override
  String get skinStudioToModern => 'Make modern skin';

  @override
  String get skinStudioToClassic => 'Make classic skin';

  @override
  String get skinStudioConvertTitle => 'Change the kind of skin?';

  @override
  String get skinStudioConvertKeeps =>
      'Your skin is not changed. The converted skin opens as a new, unsaved skin.';

  @override
  String get skinStudioConvertRefused =>
      'This skin can’t become a classic skin:';

  @override
  String get skinStudioConvert => 'Convert';

  @override
  String get skinStudioClose => 'Close';

  @override
  String get skinStudioBlockerWrongKind => 'It is already that kind of skin.';

  @override
  String get skinStudioBlockerNoSkinXml => 'It has no skin.xml.';

  @override
  String get skinStudioBlockerScripts =>
      'It has scripts, which classic skins can’t run.';

  @override
  String get skinStudioBlockerMissingFile => 'A file it names is missing.';

  @override
  String get skinStudioBlockerElement =>
      'It has an element classic skins don’t have.';

  @override
  String get skinStudioBlockerAttribute =>
      'An element has a setting classic skins can’t express.';

  @override
  String get skinStudioBlockerUnknownWindow =>
      'It has a window classic skins don’t have.';

  @override
  String get skinStudioBlockerDuplicateWindow => 'It defines a window twice.';

  @override
  String get skinStudioBlockerNoMainWindow => 'It has no main window.';

  @override
  String get skinStudioBlockerExtraLayout =>
      'A window has more than the one classic layout.';

  @override
  String get skinStudioBlockerWindowSize => 'A window is not the classic size.';

  @override
  String get skinStudioBlockerBitmap =>
      'A bitmap is not one of the classic skin’s, or is not where the classic one is.';

  @override
  String get skinStudioBlockerAmbiguousSheet =>
      'Two files stand for one classic bitmap.';

  @override
  String get skinStudioBlockerMismatch =>
      'A part of a window differs from the classic one.';

  @override
  String get skinStudioBlockerMissingElement =>
      'A part of a classic window is missing.';

  @override
  String skinStudioZoom(int zoom) {
    return '$zoom×';
  }

  @override
  String skinStudioBlocker(String path, String reason) {
    return '$path: $reason';
  }

  @override
  String skinStudioReportKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files and parts kept',
      one: '1 file or part kept',
    );
    return '$_temp0';
  }

  @override
  String skinStudioReportDropped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items are dropped:',
      one: '1 item is dropped:',
      zero: 'Nothing is dropped.',
    );
    return '$_temp0';
  }

  @override
  String skinStudioReportGenerated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files and parts made',
      one: '1 file or part made',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioToolHotspot => 'Set hotspot';

  @override
  String get skinStudioCursors => 'Cursors';

  @override
  String get skinStudioNewCursor => 'New cursor';

  @override
  String get skinStudioCursorMissing => 'Not in the skin';

  @override
  String get skinStudioMakeAnimated => 'Make animated';

  @override
  String get skinStudioImportFailed =>
      'That picture can’t be used in a cursor. Use a PNG or GIF up to 256 by 256; a strip must hold square frames.';

  @override
  String get skinStudioDuplicateFrame => 'Duplicate frame';

  @override
  String get skinStudioRemoveFrame => 'Remove frame';

  @override
  String get skinStudioFrameEarlier => 'Move frame earlier';

  @override
  String get skinStudioFrameLater => 'Move frame later';

  @override
  String get skinStudioUndoFrames => 'Undo frame change';

  @override
  String get skinStudioFrameTime => 'Time in 1/60 s';

  @override
  String get skinStudioOnionSkin => 'Onion skin';

  @override
  String skinStudioFrame(int number) {
    return 'Frame $number';
  }

  @override
  String skinStudioHotspot(int x, int y) {
    return 'Hotspot $x, $y';
  }

  @override
  String get skinStudioDebugger => 'Debugger';

  @override
  String get skinStudioResume => 'Continue';

  @override
  String get skinStudioStepOver => 'Step over';

  @override
  String get skinStudioStepInto => 'Step into';

  @override
  String get skinStudioStepOut => 'Step out';

  @override
  String get skinStudioPause => 'Pause';

  @override
  String get skinStudioDebugRunning => 'Scripts are running.';

  @override
  String get skinStudioDebugIdle => 'Preview the skin to debug its scripts.';

  @override
  String get skinStudioCallStack => 'Call stack';

  @override
  String get skinStudioLocals => 'Local variables';

  @override
  String get skinStudioGlobals => 'Global variables';

  @override
  String get skinStudioWatches => 'Watches';

  @override
  String get skinStudioAddWatch => 'Variable to watch';

  @override
  String get skinStudioNoValue => 'not available';

  @override
  String get skinStudioBreakpoints => 'Breakpoints';

  @override
  String get skinStudioRemove => 'Remove';

  @override
  String skinStudioPausedAt(String file, int line) {
    return 'Stopped at $file, line $line';
  }

  @override
  String skinStudioPausedIn(String script) {
    return 'Stopped in $script';
  }

  @override
  String get skinStudioImportImages => 'Import PNG or GIF';

  @override
  String get skinStudioImportStrip => 'Import sprite strip';

  @override
  String get skinStudioImportCursor => 'Import cursor file';

  @override
  String get skinStudioCursorUnreadable =>
      'That file isn’t a cursor that can be read.';

  @override
  String get skinStudioToolLine => 'Line';

  @override
  String get skinStudioToolRectangle => 'Rectangle';

  @override
  String get skinStudioAssignCursor => 'Choose where it’s used';

  @override
  String skinStudioUsedBy(String file) {
    return 'Use $file over:';
  }

  @override
  String get skinStudioNoTargets => 'No element of the skin has an id yet.';

  @override
  String skinStudioExportBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problems block export',
      one: '1 problem blocks export',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioIssueNoSkinXml => 'The skin has no skin.xml';

  @override
  String get skinStudioIssueXmlDeclaration =>
      'The <?xml …?> line can only be at the start of the file';

  @override
  String skinStudioIssueXmlSecondRoot(String name) {
    return '<$name> is a second outermost element; skin.xml can have only one';
  }

  @override
  String skinStudioIssueXmlUnclosed(String name) {
    return '<$name> is never closed';
  }

  @override
  String skinStudioIssueXmlUnopened(String name) {
    return '</$name> closes an element that isn\'t open';
  }

  @override
  String get skinStudioIssueXmlUnterminated =>
      'This tag or comment is never finished';

  @override
  String skinStudioIssueMissingFile(String file) {
    return '$file is named but is not there';
  }

  @override
  String skinStudioIssueNotCompiled(String file) {
    return 'This script has no compiled $file';
  }

  @override
  String skinStudioIssueUnused(String file) {
    return 'The player has no use for $file';
  }

  @override
  String get skinStudioIssueEmpty => 'The skin has no files';

  @override
  String get skinStudioIssueNoName => 'The skin has no name';

  @override
  String skinStudioIssueTooSmall(String file, String found, String size) {
    return '$file is $found, too small for the player (usually $size)';
  }

  @override
  String skinStudioIssueIncomplete(String file, String found, String size) {
    return '$file is $found, so some parts are missing (usually $size)';
  }

  @override
  String skinStudioIssueUnreadable(String file) {
    return '$file cannot be read as an image';
  }

  @override
  String skinStudioIssueOutOfDate(String file) {
    return '$file is out of date: compile the script again';
  }

  @override
  String get skinStudioFind => 'Find';

  @override
  String get skinStudioReplaceWith => 'Replace with';

  @override
  String get skinStudioReplace => 'Replace';

  @override
  String get skinStudioReplaceAll => 'Replace all';

  @override
  String get skinStudioFindNext => 'Next match';

  @override
  String get skinStudioFindPrevious => 'Previous match';

  @override
  String get skinStudioMatchCase => 'Match case';

  @override
  String get skinStudioNoMatches => 'No matches';

  @override
  String skinStudioMatchCount(int current, int total) {
    return '$current of $total';
  }

  @override
  String get skinStudioLayers => 'Layers';

  @override
  String get skinStudioAddLayer => 'Add layer';

  @override
  String get skinStudioRemoveLayer => 'Remove layer';

  @override
  String get skinStudioLayerUp => 'Move layer up';

  @override
  String get skinStudioLayerDown => 'Move layer down';

  @override
  String get skinStudioBackgroundLayer => 'Background';

  @override
  String skinStudioLayerName(int number) {
    return 'Layer $number';
  }

  @override
  String skinStudioOpacity(int percent) {
    return 'Opacity $percent%';
  }

  @override
  String get skinStudioPreviewUnavailable => 'This skin cannot be drawn here';

  @override
  String get skinStudioRefresh => 'Refresh';

  @override
  String get skinStudioOpenInTab => 'Open in a tab';

  @override
  String skinStudioOpenInTabNamed(String panel) {
    return 'Open in a tab: $panel';
  }

  @override
  String get skinStudioFileHasErrors => 'This file has errors';

  @override
  String skinStudioProblemsCount(int count) {
    return 'Problems ($count)';
  }

  @override
  String get skinStudioReferencesTab => 'References';

  @override
  String get skinStudioCollapsePanel => 'Hide the panel';

  @override
  String get skinStudioExpandPanel => 'Show the panel';

  @override
  String get skinStudioResizePanel => 'Resize the panel';

  @override
  String get skinStudioZoomFit => 'Fit';

  @override
  String get skinStudioNewScript => 'New Maki script';

  @override
  String get skinStudioNewXml => 'New XML file';

  @override
  String get skinStudioNewFile => 'New file';

  @override
  String get skinStudioAddFont => 'Add font…';

  @override
  String get skinStudioNewReadme => 'New readme';

  @override
  String get skinStudioNewLicense => 'New license';

  @override
  String skinStudioFontAdded(String path) {
    return 'Added $path and declared it in skin.xml.';
  }

  @override
  String skinStudioNotAFont(String name) {
    return '$name is not a TrueType or OpenType font.';
  }

  @override
  String get skinStudioFontsModernOnly =>
      'Only a modern skin can have its own fonts.';

  @override
  String skinStudioLeftOut(int count, String files) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Left out $count unused files: $files',
      one: 'Left out 1 unused file: $files',
    );
    return '$_temp0';
  }

  @override
  String get skinStudioDuplicate => 'Duplicate';

  @override
  String get skinStudioRename => 'Rename';

  @override
  String get skinStudioCopyFile => 'Copy';

  @override
  String get skinStudioPasteFile => 'Paste';

  @override
  String get skinStudioDelete => 'Delete';

  @override
  String get skinStudioFilePath => 'Name, with folders separated by /';

  @override
  String get skinStudioCreate => 'Create';

  @override
  String skinStudioDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get skinStudioDeleteBody => 'This can\'t be undone in the studio.';

  @override
  String skinStudioNameTaken(String name) {
    return '$name can\'t be used: it is taken or not a file name.';
  }

  @override
  String get skinStudioColor => 'Color';

  @override
  String get skinStudioColorWheel => 'Wheel';

  @override
  String get skinStudioSwatches => 'Swatches';

  @override
  String get skinStudioRgb => 'RGB';

  @override
  String get skinStudioHsl => 'HSL';

  @override
  String get skinStudioHsv => 'HSV';

  @override
  String get skinStudioRed => 'Red';

  @override
  String get skinStudioGreen => 'Green';

  @override
  String get skinStudioBlue => 'Blue';

  @override
  String get skinStudioHue => 'Hue';

  @override
  String get skinStudioSaturation => 'Saturation';

  @override
  String get skinStudioLightness => 'Lightness';

  @override
  String get skinStudioValue => 'Brightness';

  @override
  String skinStudioColorPart(String name, int value) {
    return '$name: $value';
  }

  @override
  String get skinStudioPlaceImage => 'Place image...';

  @override
  String get skinStudioEffectBevel => 'Bevel and emboss';

  @override
  String get skinStudioEffectStroke => 'Stroke';

  @override
  String get skinStudioEffectInnerShadow => 'Inner shadow';

  @override
  String get skinStudioEffectInnerGlow => 'Inner glow';

  @override
  String get skinStudioEffectSatin => 'Satin';

  @override
  String get skinStudioEffectColorOverlay => 'Color overlay';

  @override
  String get skinStudioEffectGradientOverlay => 'Gradient overlay';

  @override
  String get skinStudioEffectOuterGlow => 'Outer glow';

  @override
  String get skinStudioEffectDropShadow => 'Drop shadow';

  @override
  String get skinStudioGradientFrom => 'From';

  @override
  String get skinStudioBevelLight => 'Highlight';

  @override
  String get skinStudioBevelShade => 'Shadow';

  @override
  String get skinStudioGradientTo => 'To';

  @override
  String get skinStudioEffectAngle => 'Angle';

  @override
  String get skinStudioEffectDistance => 'Distance';

  @override
  String get skinStudioEffectSize => 'Size';

  @override
  String get skinStudioEffectSpread => 'Spread';

  @override
  String get skinStudioStrokePosition => 'Position';

  @override
  String get skinStudioStrokeOutside => 'Outside';

  @override
  String get skinStudioStrokeInside => 'Inside';

  @override
  String get skinStudioStrokeCenter => 'Center';

  @override
  String get skinStudioOk => 'OK';

  @override
  String get skinStudioLayerStyle => 'Layer style';

  @override
  String get skinStudioLayerStyleCommand => 'Layer style...';

  @override
  String get skinStudioCopyStyle => 'Copy layer style';

  @override
  String get skinStudioPasteStyle => 'Paste layer style';

  @override
  String get skinStudioClearStyle => 'Clear layer style';

  @override
  String get skinStudioEffects => 'Effects';

  @override
  String get skinStudioShowAllEffects => 'Show all effects';

  @override
  String get skinStudioHideAllEffects => 'Hide all effects';

  @override
  String get skinStudioExpandEffects => 'Expand effects';

  @override
  String get skinStudioCollapseEffects => 'Collapse effects';

  @override
  String skinStudioTurnOnEffect(String name) {
    return 'Turn on $name';
  }

  @override
  String skinStudioTurnOffEffect(String name) {
    return 'Turn off $name';
  }

  @override
  String skinStudioShowEffect(String name) {
    return 'Show $name';
  }

  @override
  String skinStudioHideEffect(String name) {
    return 'Hide $name';
  }

  @override
  String get skinStudioPreviousColor => 'Previous color';

  @override
  String get skinStudioRecentColors => 'Recently used';

  @override
  String get skinStudioPictureColors => 'In this picture';

  @override
  String get skinStudioTools => 'Tools';

  @override
  String get skinStudioActions => 'Edit';

  @override
  String get skinStudioZoomBar => 'Zoom';

  @override
  String skinStudioMoveNamed(String name) {
    return 'Move $name';
  }

  @override
  String get skinStudioTurnToolbar => 'Turn the toolbar';

  @override
  String get skinStudioPicturePreview => 'Preview';

  @override
  String get skinStudioForegroundColor => 'Foreground color';

  @override
  String get skinStudioBackgroundColor => 'Background color';

  @override
  String get skinStudioSwapColors => 'Swap colors (X)';

  @override
  String get skinStudioDefaultColors => 'Black and white (D)';

  @override
  String get skinStudioHideLayer => 'Hide layer';

  @override
  String get skinStudioShowLayer => 'Show layer';

  @override
  String get skinStudioFilledShapes => 'Filled';

  @override
  String get skinStudioShapeRounded => 'Rounded rectangle';

  @override
  String get skinStudioShapeEllipse => 'Ellipse';

  @override
  String get skinStudioShapeTriangle => 'Triangle';

  @override
  String get skinStudioShapeHexagon => 'Hexagon';

  @override
  String get skinStudioExampleSong => 'Ampersand - First Light';

  @override
  String get skinStudioExampleSecondSong => 'The Test Signals - Sine of Life';

  @override
  String get skinStudioExampleThirdSong => 'Placeholder - Untitled Waltz';

  @override
  String get skinStudioHideFiles => 'Hide the files';

  @override
  String get skinStudioShowFiles => 'Show the files';

  @override
  String get skinStudioRenameLayer => 'Rename';

  @override
  String get skinStudioLockLayer => 'Lock layer';

  @override
  String get skinStudioUnlockLayer => 'Unlock layer';

  @override
  String get skinStudioGroupLayers => 'Group';

  @override
  String get skinStudioUngroup => 'Ungroup';

  @override
  String get skinStudioProperties => 'Properties';

  @override
  String get skinStudioPropertyX => 'X';

  @override
  String get skinStudioPropertyY => 'Y';

  @override
  String get skinStudioPropertyWidth => 'Width';

  @override
  String get skinStudioPropertyHeight => 'Height';

  @override
  String get skinStudioPropertyRotation => 'Rotation';

  @override
  String get skinStudioPropertyStrokeWidth => 'Stroke width';

  @override
  String get skinStudioPropertyStroke => 'Stroke';

  @override
  String get skinStudioPropertyFill => 'Fill';

  @override
  String get skinStudioPropertyStartX => 'Start X';

  @override
  String get skinStudioPropertyStartY => 'Start Y';

  @override
  String get skinStudioPropertyEndX => 'End X';

  @override
  String get skinStudioPropertyEndY => 'End Y';

  @override
  String get skinStudioPropertyStartColor => 'Start color';

  @override
  String get skinStudioPropertyEndColor => 'End color';

  @override
  String skinStudioPropertyCorner(int number) {
    return 'Corner $number radius';
  }

  @override
  String get skinStudioDuplicateLayer => 'Duplicate layer';

  @override
  String get skinStudioMergeDown => 'Merge down';

  @override
  String get skinStudioFlatten => 'Flatten image';

  @override
  String skinStudioLayerCopy(String name) {
    return '$name copy';
  }

  @override
  String get skinStudioGoToLine => 'Go to line';

  @override
  String get skinStudioFold => 'Fold block';

  @override
  String get skinStudioSectionText =>
      'Colors and font of the playlist. Normal is a track, Current the one playing, NormalBG the background, SelectedBG a selected row. MbFG and MbBG color the text in the video window.';

  @override
  String get skinStudioSectionMisc =>
      'Extra options. UseGenNums=1 asks for window title numbers from gen.bmp; Amped does not use it.';

  @override
  String skinStudioSectionVisBackground(int n) {
    return 'Color $n: the background of the visualization.';
  }

  @override
  String skinStudioSectionVisDots(int n) {
    return 'Color $n: the grid of dots behind the visualization.';
  }

  @override
  String skinStudioSectionVisSpectrum(int n, int row) {
    return 'Color $n: spectrum analyzer bars, row $row of 16 from the top.';
  }

  @override
  String skinStudioSectionVisScope(int n, int step) {
    return 'Color $n: oscilloscope line, step $step of 5 out from the center.';
  }

  @override
  String skinStudioSectionVisPeaks(int n) {
    return 'Color $n: the peak marks that fall above the spectrum bars.';
  }

  @override
  String skinStudioEditColor(int line) {
    return 'Edit color, line $line';
  }

  @override
  String get skinStudioUnfold => 'Unfold block';

  @override
  String get skinStudioPlay => 'Play';

  @override
  String get skinStudioPreviousFrame => 'Previous frame';

  @override
  String get skinStudioNextFrame => 'Next frame';

  @override
  String get skinStudioReverseFrames => 'Reverse frames';

  @override
  String get skinStudioPingPong => 'Play forward, then back';

  @override
  String get skinStudioTimeAll => 'Give every frame this time';

  @override
  String get skinStudioOnionBefore => 'Frames before';

  @override
  String get skinStudioOnionAfter => 'Frames after';

  @override
  String get skinStudioSearchTab => 'Search';

  @override
  String get skinStudioSearchInFiles => 'Search all files';

  @override
  String skinStudioSearchCount(int matches, int files) {
    return '$matches in $files';
  }

  @override
  String skinStudioReplaceInFilesAsk(int matches, int files) {
    return 'Replace $matches matches in $files files? This cannot be undone across files.';
  }

  @override
  String get skinStudioRenameSymbol => 'Rename symbol';

  @override
  String skinStudioRenameSymbolBody(String name) {
    return 'New name for $name';
  }

  @override
  String get skinStudioRenameConfirm => 'Rename';

  @override
  String get skinStudioHueSaturation => 'Hue and saturation';

  @override
  String get skinStudioReplaceColor => 'Replace color';

  @override
  String get skinStudioApply => 'Apply';

  @override
  String get skinStudioColorRange => 'Tolerance';

  @override
  String get skinStudioBlend => 'Blend';

  @override
  String get skinStudioBlendNormal => 'Normal';

  @override
  String get skinStudioBlendMultiply => 'Multiply';

  @override
  String get skinStudioBlendScreen => 'Screen';

  @override
  String get skinStudioBlendOverlay => 'Overlay';

  @override
  String get skinStudioBlendDarken => 'Darken';

  @override
  String get skinStudioBlendLighten => 'Lighten';

  @override
  String get skinStudioMirrorX => 'Mirror left and right';

  @override
  String get skinStudioMirrorY => 'Mirror top and bottom';

  @override
  String get skinStudioToolText => 'Text';

  @override
  String get skinStudioText => 'Text to draw';

  @override
  String get skinStudioTextSize => 'Size in pixels';

  @override
  String get skinStudioCompareSaved => 'Compare with saved';

  @override
  String get skinStudioCompareBody =>
      'Lines marked - are saved, lines marked + are new.';

  @override
  String get skinStudioFrameUnit => '/60 s';

  @override
  String get skinStudioWelcomeTitle => 'Skin Studio';

  @override
  String get skinStudioWelcomeStart => 'Start';

  @override
  String get skinStudioWelcomeRecent => 'Recent';

  @override
  String get skinStudioWelcomeNewClassic => 'New classic skin';

  @override
  String get skinStudioWelcomeNewModern => 'New modern skin';

  @override
  String get skinStudioWelcomeRecommended => 'Recommended';

  @override
  String get skinStudioWelcomeAdvanced => 'Advanced';

  @override
  String get skinStudioWelcomeClassicBody =>
      'Pictures for the player\'s windows, which keep their layout. You draw them in the editor, with no code to write.';

  @override
  String get skinStudioWelcomeModernBody =>
      'Your own windows, shapes and behavior in XML and Maki scripts, starting from Amped Modern.';

  @override
  String get skinStudioWelcomeConversionNote =>
      'A classic skin can be converted to a modern one later. A modern skin cannot be converted back once it uses anything a classic skin lacks.';

  @override
  String get skinStudioWelcomeOpenFile => 'Open a skin file...';

  @override
  String get skinStudioWelcomeOpenFolder => 'Open a folder...';

  @override
  String get skinStudioWelcomeNoRecent =>
      'Skins you open or save show up here.';

  @override
  String get skinStudioWelcomeMissing => 'Not found';

  @override
  String skinStudioWelcomeForget(String name) {
    return 'Remove $name from recent skins';
  }

  @override
  String skinStudioLayerStyleTitle(String name) {
    return 'Layer style: $name';
  }

  @override
  String get skinStudioPreviewStyle => 'Preview';

  @override
  String get skinStudioDismiss => 'Dismiss message';

  @override
  String get skinStudioPickFailed => 'Could not open a picture to place.';

  @override
  String skinStudioPlaceFailed(String name) {
    return 'Could not place $name. It is not a picture the studio can read.';
  }

  @override
  String skinStudioLayersUnread(String name) {
    return 'The layers of $name could not be read, so it opened flattened. Saving it drops them.';
  }

  @override
  String skinStudioWelcomeOpenFailed(String name) {
    return 'Could not open $name. It may have been moved, or it is not a skin.';
  }

  @override
  String get skinStudioMenuFile => 'File';

  @override
  String get skinStudioMenuEdit => 'Edit';

  @override
  String get skinStudioMenuDocument => 'Document';

  @override
  String get skinStudioMenuLayer => 'Layer';

  @override
  String get skinStudioMenuSelect => 'Select';

  @override
  String get skinStudioMenuView => 'View';

  @override
  String get skinStudioMenuWindow => 'Window';

  @override
  String get skinStudioMenuHelp => 'Help';

  @override
  String get skinStudioMenuMore => 'More';

  @override
  String get skinStudioMenuNewClassic => 'Classic skin';

  @override
  String get skinStudioMenuNewModern => 'Modern skin';

  @override
  String get skinStudioOpenFolderCommand => 'Open folder...';

  @override
  String get skinStudioOpenRecent => 'Open recent';

  @override
  String get skinStudioCloseTabCommand => 'Close tab';

  @override
  String get skinStudioCloseSkin => 'Close skin';

  @override
  String get skinStudioConvertCommand => 'Convert skin...';

  @override
  String get skinStudioExportCommand => 'Export as skin...';

  @override
  String get skinStudioCut => 'Cut';

  @override
  String get skinStudioFreeTransform => 'Free transform';

  @override
  String get skinStudioFindCommand => 'Find...';

  @override
  String get skinStudioFindInFilesCommand => 'Find in files...';

  @override
  String get skinStudioCanvasSizeCommand => 'Canvas size...';

  @override
  String get skinStudioHueSaturationCommand => 'Hue and saturation...';

  @override
  String get skinStudioReplaceColorCommand => 'Replace color...';

  @override
  String get skinStudioImportImagesCommand => 'Import PNG or GIF...';

  @override
  String get skinStudioImportStripCommand => 'Import sprite strip...';

  @override
  String get skinStudioGoTo => 'Go to';

  @override
  String get skinStudioGoToFileItem => 'File';

  @override
  String get skinStudioGoToSymbolItem => 'Symbol';

  @override
  String get skinStudioGoToLineItem => 'Line';

  @override
  String get skinStudioGoToDefinitionItem => 'Definition';

  @override
  String get skinStudioGoToReferencesItem => 'References';

  @override
  String get skinStudioNewLayer => 'New layer';

  @override
  String get skinStudioRenameLayerCommand => 'Rename layer...';

  @override
  String get skinStudioLayerMask => 'Layer mask';

  @override
  String get skinStudioSelectAll => 'Select all';

  @override
  String get skinStudioDeselect => 'Deselect';

  @override
  String get skinStudioInvertSelection => 'Invert selection';

  @override
  String get skinStudioCommandPaletteCommand => 'Command palette...';

  @override
  String get skinStudioSkinPreview => 'Skin preview';

  @override
  String get skinStudioStudioGuide => 'Studio guide';

  @override
  String skinStudioBlendNamed(String mode) {
    return 'Blend: $mode';
  }

  @override
  String get skinStudioNotExported => 'Not exported yet';

  @override
  String get skinStudioChangedSinceExport => 'Changed since export';

  @override
  String get skinStudioExportHint =>
      'Saving keeps your project. Export makes the skin file that Amped and other players can use.';

  @override
  String get skinStudioFeather => 'Feather';

  @override
  String get skinStudioFeatherCommand => 'Feather...';

  @override
  String get skinStudioFeatherRadius => 'Radius';

  @override
  String skinStudioFeatherAmount(int amount) {
    return 'Feather $amount';
  }

  @override
  String get skinStudioLessFeather => 'Less feather';

  @override
  String get skinStudioMoreFeather => 'More feather';

  @override
  String get skinStudioRevealAll => 'Reveal all';

  @override
  String get skinStudioHideAll => 'Hide all';

  @override
  String get skinStudioRevealSelection => 'Reveal selection';

  @override
  String get skinStudioHideSelection => 'Hide selection';

  @override
  String get skinStudioFromTransparency => 'From transparency';

  @override
  String get skinStudioMaskEnabled => 'Enabled';

  @override
  String get skinStudioMaskLinked => 'Linked';

  @override
  String get skinStudioInvertMask => 'Invert mask';

  @override
  String get skinStudioCreateClipping => 'Create clipping mask';

  @override
  String get skinStudioReleaseClipping => 'Release clipping mask';

  @override
  String get skinStudioLayerPixels => 'Layer pixels';

  @override
  String get skinStudioGroupMask => 'Group mask';

  @override
  String get skinStudioUnlinkMask => 'Unlink the mask';

  @override
  String get skinStudioLinkMask => 'Link the mask';

  @override
  String get skinStudioToolPen => 'Pen';

  @override
  String get skinStudioPathSelect => 'Make selection';

  @override
  String get skinStudioPathFill => 'Fill path';

  @override
  String get skinStudioPathStroke => 'Stroke path';

  @override
  String get skinStudioPathMask => 'Add vector mask';

  @override
  String get skinStudioVectorMask => 'Vector mask';

  @override
  String get skinStudioEditVectorMask => 'Edit with the pen';

  @override
  String get skinStudioDeleteVectorMask => 'Delete vector mask';

  @override
  String get skinStudioVectorRevealAll => 'Vector mask revealing all';

  @override
  String get skinStudioVectorHideAll => 'Vector mask hiding all';

  @override
  String get skinStudioRasterizeVectorMask => 'Rasterize vector mask';

  @override
  String get skinStudioOpacityLabel => 'Opacity';

  @override
  String get skinStudioRemoveGroup => 'Delete group';

  @override
  String get skinStudioMaskDensityLabel => 'Density %';

  @override
  String get skinStudioMaskFeatherLabel => 'Feather';

  @override
  String get skinStudioDrawingOnMask =>
      'Drawing on the mask: black hides, white shows';

  @override
  String get skinStudioShowMaskOnly => 'Show mask only';

  @override
  String get skinStudioShowPicture => 'Show the picture';

  @override
  String get skinStudioShowMaskOverlay => 'Show mask over the picture';

  @override
  String get skinStudioDisableMask => 'Disable mask';

  @override
  String get skinStudioEnableMask => 'Enable mask';

  @override
  String get skinStudioToolBrush => 'Brush';

  @override
  String skinStudioNewNamed(String name) {
    return 'New $name';
  }

  @override
  String get skinStudioNewToStudio =>
      'New to the studio? The reference explains every file.';

  @override
  String get skinStudioEditWindows => 'Edit windows together';

  @override
  String get skinStudioWindowsTab => 'Windows';

  @override
  String get skinStudioWindowArtLayer => 'Window art';

  @override
  String get skinStudioSprites => 'Sprites';

  @override
  String get skinStudioAllSprites => 'All sprites';

  @override
  String get skinStudioMainWindow => 'Main window';

  @override
  String get skinStudioEqualizerWindow => 'Equalizer';

  @override
  String get skinStudioPlaylistWindow => 'Playlist';

  @override
  String get skinStudioSharedSprite => 'Shared by several places';
}
