import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'skin_studio_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of SkinStudioLocalizations
/// returned by `SkinStudioLocalizations.of(context)`.
///
/// Applications need to include `SkinStudioLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/skin_studio_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
///   supportedLocales: SkinStudioLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the SkinStudioLocalizations.supportedLocales
/// property.
abstract class SkinStudioLocalizations {
  SkinStudioLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static SkinStudioLocalizations of(BuildContext context) {
    return Localizations.of<SkinStudioLocalizations>(
      context,
      SkinStudioLocalizations,
    )!;
  }

  static const LocalizationsDelegate<SkinStudioLocalizations> delegate =
      _SkinStudioLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Heading of the list of a skin's files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get skinStudioFiles;

  /// Heading of the list of problems found in a script.
  ///
  /// In en, this message translates to:
  /// **'Problems'**
  String get skinStudioProblems;

  /// Shown in the problems list when the open script has none.
  ///
  /// In en, this message translates to:
  /// **'No problems'**
  String get skinStudioNoProblems;

  /// Where a problem is: the file and line.
  ///
  /// In en, this message translates to:
  /// **'{path}, line {line}'**
  String skinStudioProblemPlace(String path, int line);

  /// Label of a problem that does not stop a script from compiling.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get skinStudioWarning;

  /// Heading and button for the Maki language reference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get skinStudioReference;

  /// Hint in the reference's search box.
  ///
  /// In en, this message translates to:
  /// **'Search the reference'**
  String get skinStudioSearchReference;

  /// Heading of the events a Maki class has.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get skinStudioEvents;

  /// Heading of the functions a Maki class has.
  ///
  /// In en, this message translates to:
  /// **'Functions'**
  String get skinStudioFunctions;

  /// Says which class a Maki class extends.
  ///
  /// In en, this message translates to:
  /// **'extends {parent}'**
  String skinStudioExtends(String parent);

  /// Shown when the reference search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the reference matches.'**
  String get skinStudioNoReferenceMatches;

  /// Toggle that shows the guides dragged out of the rulers.
  ///
  /// In en, this message translates to:
  /// **'Guides'**
  String get skinStudioGuides;

  /// The reference's list of Maki classes.
  ///
  /// In en, this message translates to:
  /// **'Classes'**
  String get skinStudioClasses;

  /// Button that goes from one Maki class back to the list.
  ///
  /// In en, this message translates to:
  /// **'All classes'**
  String get skinStudioAllClasses;

  /// Button that goes from one guide back to the list.
  ///
  /// In en, this message translates to:
  /// **'All guides'**
  String get skinStudioAllGuides;

  /// Heading and button for the list of what a script declares.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get skinStudioOutline;

  /// Shown in the outline of a file with no declarations.
  ///
  /// In en, this message translates to:
  /// **'Nothing is declared here.'**
  String get skinStudioNoOutline;

  /// Hint in the command palette's search box.
  ///
  /// In en, this message translates to:
  /// **'Type a command'**
  String get skinStudioCommandHint;

  /// Command that picks a file of the skin to open.
  ///
  /// In en, this message translates to:
  /// **'Go to file'**
  String get skinStudioGoToFile;

  /// Command that picks a name declared in a script to go to.
  ///
  /// In en, this message translates to:
  /// **'Go to symbol'**
  String get skinStudioGoToSymbol;

  /// Command that goes to where a name is declared.
  ///
  /// In en, this message translates to:
  /// **'Go to definition'**
  String get skinStudioGoToDefinition;

  /// Command that lists where a name is used.
  ///
  /// In en, this message translates to:
  /// **'Find references'**
  String get skinStudioFindReferences;

  /// Command that shows the parameters of the call at the caret; also labels the hint.
  ///
  /// In en, this message translates to:
  /// **'Parameter hints'**
  String get skinStudioParameterHints;

  /// Command that comments or uncomments the selected lines.
  ///
  /// In en, this message translates to:
  /// **'Toggle comment'**
  String get skinStudioToggleComment;

  /// Button that puts away the list of references.
  ///
  /// In en, this message translates to:
  /// **'Close references'**
  String get skinStudioCloseReferences;

  /// Heading of the list of where a name is used.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No references} =1{1 reference} other{{count} references}}'**
  String skinStudioReferenceCount(int count);

  /// Button that shows the classic window a bitmap builds beside it.
  ///
  /// In en, this message translates to:
  /// **'Show the window'**
  String get skinStudioShowWindow;

  /// Button that goes to the XML element that defines the picked part of a picture.
  ///
  /// In en, this message translates to:
  /// **'Show in XML'**
  String get skinStudioShowInXml;

  /// Label of the preview of a classic window.
  ///
  /// In en, this message translates to:
  /// **'The window the bitmap builds'**
  String get skinStudioWindowView;

  /// Button that saves the skin.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get skinStudioSave;

  /// Button that compiles the open Maki script.
  ///
  /// In en, this message translates to:
  /// **'Compile'**
  String get skinStudioCompile;

  /// Button and command that turns line wrapping in the code editor on or off.
  ///
  /// In en, this message translates to:
  /// **'Wrap lines'**
  String get skinStudioWrapLines;

  /// Button that sets out the open script neatly.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get skinStudioFormat;

  /// Button that packs the skin into a file.
  ///
  /// In en, this message translates to:
  /// **'Export as skin'**
  String get skinStudioExport;

  /// Message after a script compiled, with the file written.
  ///
  /// In en, this message translates to:
  /// **'Compiled {file}'**
  String skinStudioCompiled(String file);

  /// Message after a script failed to compile, with the number of errors.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 error} other{{count} errors}}'**
  String skinStudioCompileFailed(int count);

  /// Message when Compile is used on a file that is not a script.
  ///
  /// In en, this message translates to:
  /// **'Open a Maki script (.m) to compile it.'**
  String get skinStudioNotAScript;

  /// Tooltip of the mark on a tab with changes that are not saved.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get skinStudioUnsaved;

  /// Tooltip of a tab's close button.
  ///
  /// In en, this message translates to:
  /// **'Close {name}'**
  String skinStudioCloseTab(String name);

  /// Names the kind of skin being edited: a set of bitmaps.
  ///
  /// In en, this message translates to:
  /// **'Classic skin'**
  String get skinStudioKindClassic;

  /// Names the kind of skin being edited: XML and scripts.
  ///
  /// In en, this message translates to:
  /// **'Modern skin'**
  String get skinStudioKindModern;

  /// Shown in the editor area when no file is open.
  ///
  /// In en, this message translates to:
  /// **'Choose a file from the list to open it.'**
  String get skinStudioNothingOpen;

  /// Shown when a file is neither text nor an image.
  ///
  /// In en, this message translates to:
  /// **'This file can\'t be shown here.'**
  String get skinStudioCannotShow;

  /// Size of an image shown in the studio.
  ///
  /// In en, this message translates to:
  /// **'{width} × {height} pixels'**
  String skinStudioImageSize(int width, int height);

  /// Accessibility label of the code editor.
  ///
  /// In en, this message translates to:
  /// **'Code editor'**
  String get skinStudioEditor;

  /// Accessibility label of the list of completions.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get skinStudioSuggestions;

  /// Button that opens a skin from a file or folder.
  ///
  /// In en, this message translates to:
  /// **'Open...'**
  String get skinStudioOpen;

  /// Button that opens the menu of kinds of skin to start a new one of.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get skinStudioNew;

  /// Button that shows a second open file beside the first.
  ///
  /// In en, this message translates to:
  /// **'Split side by side'**
  String get skinStudioSplitRight;

  /// Button that shows a second open file below the first.
  ///
  /// In en, this message translates to:
  /// **'Split top and bottom'**
  String get skinStudioSplitDown;

  /// Button that goes back to showing one file.
  ///
  /// In en, this message translates to:
  /// **'Close the split'**
  String get skinStudioUnsplit;

  /// Accessibility label of the bar that is dragged to resize the two files shown at once.
  ///
  /// In en, this message translates to:
  /// **'Resize the split'**
  String get skinStudioResizeSplit;

  /// Question shown when the skin studio would close or open another skin while a skin has changes that are not saved.
  ///
  /// In en, this message translates to:
  /// **'Save your changes?'**
  String get skinStudioLeaveTitle;

  /// Says how many files have changes that are not saved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file has changes that aren’t saved.} other{{count} files have changes that aren’t saved.}}'**
  String skinStudioLeaveBody(int count);

  /// Answer that leaves the changes unsaved.
  ///
  /// In en, this message translates to:
  /// **'Don’t save'**
  String get skinStudioDontSave;

  /// Answer that keeps the studio as it is.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get skinStudioCancel;

  /// Button that puts the skin being edited on in the player, to see it work.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get skinStudioPreview;

  /// Button that puts the player's own skin back.
  ///
  /// In en, this message translates to:
  /// **'Stop preview'**
  String get skinStudioStopPreview;

  /// Heading of the panel that lists what the studio reports as it works.
  ///
  /// In en, this message translates to:
  /// **'Console'**
  String get skinStudioConsole;

  /// Button that empties the console.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get skinStudioClearConsole;

  /// Shown in the console before it has a line.
  ///
  /// In en, this message translates to:
  /// **'Nothing reported yet'**
  String get skinStudioConsoleEmpty;

  /// Button and command: run the open script and show what it says.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get skinStudioRun;

  /// Button and command: end the script that is running.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get skinStudioStopRun;

  /// Console line: a script was started.
  ///
  /// In en, this message translates to:
  /// **'Running {file}'**
  String skinStudioRunStarted(String file);

  /// Console line: the running script was ended.
  ///
  /// In en, this message translates to:
  /// **'Script stopped'**
  String get skinStudioRunStopped;

  /// Console line: running a script failed.
  ///
  /// In en, this message translates to:
  /// **'The script couldn\'t be run: {reason}'**
  String skinStudioRunFailed(String reason);

  /// Command: save every file of the project.
  ///
  /// In en, this message translates to:
  /// **'Save all'**
  String get skinStudioSaveAll;

  /// Title of the question asked on closing a tab with changes.
  ///
  /// In en, this message translates to:
  /// **'Save changes to {name}?'**
  String skinStudioCloseFileTitle(String name);

  /// Body of the question asked on closing a tab with changes.
  ///
  /// In en, this message translates to:
  /// **'Your changes will be lost if you don\'t save them.'**
  String get skinStudioCloseFileBody;

  /// Toggle of the search in files.
  ///
  /// In en, this message translates to:
  /// **'Use regular expression'**
  String get skinStudioUseRegex;

  /// Under the search field.
  ///
  /// In en, this message translates to:
  /// **'That isn\'t a valid regular expression'**
  String get skinStudioBadRegex;

  /// Console line: the skin was put on in the player to be looked at.
  ///
  /// In en, this message translates to:
  /// **'Preview started'**
  String get skinStudioPreviewStarted;

  /// Console line: the skin was taken off again.
  ///
  /// In en, this message translates to:
  /// **'Preview stopped'**
  String get skinStudioPreviewStopped;

  /// Drawing tool that colors pixels.
  ///
  /// In en, this message translates to:
  /// **'Pencil'**
  String get skinStudioToolPencil;

  /// Drawing tool that clears pixels: transparent in a PNG, black in a BMP.
  ///
  /// In en, this message translates to:
  /// **'Eraser'**
  String get skinStudioToolEraser;

  /// Drawing tool that colors a whole area of one color.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get skinStudioToolFill;

  /// Drawing tool that takes the color of a pixel.
  ///
  /// In en, this message translates to:
  /// **'Pick color'**
  String get skinStudioToolPicker;

  /// Drawing tool that marks a rectangle of pixels.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get skinStudioToolSelect;

  /// Takes back the last change to an image.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get skinStudioUndo;

  /// Does again the change just undone.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get skinStudioRedo;

  /// Copies the marked pixels.
  ///
  /// In en, this message translates to:
  /// **'Copy selection'**
  String get skinStudioCopy;

  /// Puts the copied pixels on the image.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get skinStudioPaste;

  /// Makes the image's pixels larger on screen.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get skinStudioZoomIn;

  /// Makes the image's pixels smaller on screen.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get skinStudioZoomOut;

  /// Toggle that draws lines between pixels.
  ///
  /// In en, this message translates to:
  /// **'Pixel grid'**
  String get skinStudioGrid;

  /// Toggle that draws a named box around each part of a skin's image.
  ///
  /// In en, this message translates to:
  /// **'Part map'**
  String get skinStudioPartMap;

  /// Toggle that shows rulers along a picture.
  ///
  /// In en, this message translates to:
  /// **'Rulers'**
  String get skinStudioRulers;

  /// Removes every guide of the picture.
  ///
  /// In en, this message translates to:
  /// **'Clear guides'**
  String get skinStudioClearGuides;

  /// What a screen reader calls the ruler above a picture.
  ///
  /// In en, this message translates to:
  /// **'Top ruler'**
  String get skinStudioRulerTop;

  /// What a screen reader calls the ruler left of a picture.
  ///
  /// In en, this message translates to:
  /// **'Left ruler'**
  String get skinStudioRulerLeft;

  /// Toggle that makes drawing snap to the guides without holding a key.
  ///
  /// In en, this message translates to:
  /// **'Snap to guides'**
  String get skinStudioSnapToGuides;

  /// Changes the width and height of a picture.
  ///
  /// In en, this message translates to:
  /// **'Canvas size'**
  String get skinStudioCanvasSize;

  /// The width of a picture, in pixels.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get skinStudioCanvasWidth;

  /// The height of a picture, in pixels.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get skinStudioCanvasHeight;

  /// A row of the grid that says where a picture stays as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get skinStudioAnchorTop;

  /// A row of the grid that says where a picture stays as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'Middle'**
  String get skinStudioAnchorMiddle;

  /// A row of the grid that says where a picture stays as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get skinStudioAnchorBottom;

  /// A column of the grid that says where a picture stays as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get skinStudioAnchorLeft;

  /// A column of the grid that says where a picture stays as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'center'**
  String get skinStudioAnchorCenter;

  /// A column of the grid that says where a picture stays as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'right'**
  String get skinStudioAnchorRight;

  /// Keeps the picture at one of nine places as its canvas is resized.
  ///
  /// In en, this message translates to:
  /// **'Pin {row} {column}'**
  String skinStudioAnchor(String row, String column);

  /// Swatch that picks no color.
  ///
  /// In en, this message translates to:
  /// **'Transparent'**
  String get skinStudioTransparent;

  /// Button that copies the color's hex code.
  ///
  /// In en, this message translates to:
  /// **'Copy the color'**
  String get skinStudioCopyColor;

  /// Button that takes a color from the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Paste a color'**
  String get skinStudioPasteColor;

  /// Heading of the colors the person keeps.
  ///
  /// In en, this message translates to:
  /// **'My swatches'**
  String get skinStudioMySwatches;

  /// Button and menu entry that keeps a color.
  ///
  /// In en, this message translates to:
  /// **'Add to my swatches'**
  String get skinStudioAddSwatch;

  /// Menu entry that stops keeping a color.
  ///
  /// In en, this message translates to:
  /// **'Remove swatch'**
  String get skinStudioRemoveSwatch;

  /// Tool that picks an oval of pixels.
  ///
  /// In en, this message translates to:
  /// **'Elliptical selection'**
  String get skinStudioToolSelectEllipse;

  /// Tool that picks the pixels inside a line drawn by hand.
  ///
  /// In en, this message translates to:
  /// **'Lasso'**
  String get skinStudioToolLasso;

  /// Tool that picks pixels of a like color.
  ///
  /// In en, this message translates to:
  /// **'Magic wand'**
  String get skinStudioToolWand;

  /// How many pixels across the brush is.
  ///
  /// In en, this message translates to:
  /// **'{size} px'**
  String skinStudioBrushSize(int size);

  /// How hard the edge of the brush is.
  ///
  /// In en, this message translates to:
  /// **'{percent}% hard'**
  String skinStudioHardness(int percent);

  /// Button that fades the brush's edge more.
  ///
  /// In en, this message translates to:
  /// **'Softer brush'**
  String get skinStudioSofterBrush;

  /// Button that fades the brush's edge less.
  ///
  /// In en, this message translates to:
  /// **'Harder brush'**
  String get skinStudioHarderBrush;

  /// Button that narrows the brush.
  ///
  /// In en, this message translates to:
  /// **'Smaller brush'**
  String get skinStudioSmallerBrush;

  /// Button that widens the brush.
  ///
  /// In en, this message translates to:
  /// **'Larger brush'**
  String get skinStudioLargerBrush;

  /// Toggle between a round and a square brush.
  ///
  /// In en, this message translates to:
  /// **'Round brush'**
  String get skinStudioRoundBrush;

  /// How far a color may be from the picked one to be taken.
  ///
  /// In en, this message translates to:
  /// **'Tolerance {amount}'**
  String skinStudioTolerance(int amount);

  /// Button that lowers the color tolerance.
  ///
  /// In en, this message translates to:
  /// **'Less tolerance'**
  String get skinStudioLessTolerance;

  /// Button that raises the color tolerance.
  ///
  /// In en, this message translates to:
  /// **'More tolerance'**
  String get skinStudioMoreTolerance;

  /// Toggle that keeps filling and the magic wand to connected pixels.
  ///
  /// In en, this message translates to:
  /// **'Joined pixels only'**
  String get skinStudioContiguous;

  /// Tool that picks, moves and resizes shapes.
  ///
  /// In en, this message translates to:
  /// **'Selection'**
  String get skinStudioToolMove;

  /// Tool that moves one corner of a shape.
  ///
  /// In en, this message translates to:
  /// **'Direct selection'**
  String get skinStudioToolDirect;

  /// Tool that draws one color running into another.
  ///
  /// In en, this message translates to:
  /// **'Gradient'**
  String get skinStudioToolGradient;

  /// How far a corner is rounded.
  ///
  /// In en, this message translates to:
  /// **'Radius {pixels}'**
  String skinStudioCornerRadius(int pixels);

  /// Button that rounds corners less.
  ///
  /// In en, this message translates to:
  /// **'Sharper corners'**
  String get skinStudioLessRounded;

  /// Button that rounds corners more.
  ///
  /// In en, this message translates to:
  /// **'Rounder corners'**
  String get skinStudioMoreRounded;

  /// Toggle between a straight and a circular gradient.
  ///
  /// In en, this message translates to:
  /// **'Radial gradient'**
  String get skinStudioRadialGradient;

  /// Button that puts the layer, or the picked layers, in a new group.
  ///
  /// In en, this message translates to:
  /// **'Put in a new group'**
  String get skinStudioGroupLayer;

  /// Button that removes a layer from its group.
  ///
  /// In en, this message translates to:
  /// **'Take out of the group'**
  String get skinStudioUngroupLayer;

  /// Name of a new layer group.
  ///
  /// In en, this message translates to:
  /// **'Group {number}'**
  String skinStudioGroupName(int number);

  /// Eye button of a layer group.
  ///
  /// In en, this message translates to:
  /// **'Hide group'**
  String get skinStudioHideGroup;

  /// Eye button of a hidden layer group.
  ///
  /// In en, this message translates to:
  /// **'Show group'**
  String get skinStudioShowGroup;

  /// Button that hides a group's layers in the list.
  ///
  /// In en, this message translates to:
  /// **'Collapse group'**
  String get skinStudioCollapseGroup;

  /// Button that lists a group's layers.
  ///
  /// In en, this message translates to:
  /// **'Expand group'**
  String get skinStudioExpandGroup;

  /// Button that gives a layer a mask.
  ///
  /// In en, this message translates to:
  /// **'Add a layer mask'**
  String get skinStudioAddMask;

  /// Button that drops a layer's mask.
  ///
  /// In en, this message translates to:
  /// **'Remove the mask'**
  String get skinStudioRemoveMask;

  /// Button that bakes a mask into its layer.
  ///
  /// In en, this message translates to:
  /// **'Apply the mask'**
  String get skinStudioApplyMask;

  /// Button that directs drawing to the mask.
  ///
  /// In en, this message translates to:
  /// **'Draw on the mask'**
  String get skinStudioEditMask;

  /// Name of a layer holding a gradient.
  ///
  /// In en, this message translates to:
  /// **'Gradient'**
  String get skinStudioGradientLayer;

  /// Heading of a bitmap's picture in the reference.
  ///
  /// In en, this message translates to:
  /// **'{name}.bmp, {width} × {height}'**
  String skinStudioSheetSize(String name, int width, int height);

  /// What a screen reader says for a bitmap's picture.
  ///
  /// In en, this message translates to:
  /// **'The pieces of {name}.bmp'**
  String skinStudioSheetPicture(String name);

  /// Where a piece is on a bitmap and how large it is.
  ///
  /// In en, this message translates to:
  /// **'{x}, {y} · {width} × {height}'**
  String skinStudioSpritePlace(int x, int y, int width, int height);

  /// Hint of the box where a color is typed as six hexadecimal digits.
  ///
  /// In en, this message translates to:
  /// **'Hex color'**
  String get skinStudioHexColor;

  /// Accessibility label of the area where an image is drawn on.
  ///
  /// In en, this message translates to:
  /// **'Drawing area'**
  String get skinStudioCanvas;

  /// Button that goes from the image being drawn to the code being written, and back.
  ///
  /// In en, this message translates to:
  /// **'Switch between graphics and code'**
  String get skinStudioToggleGraphics;

  /// Button that turns a classic skin into a modern one.
  ///
  /// In en, this message translates to:
  /// **'Make modern skin'**
  String get skinStudioToModern;

  /// Button that turns a modern skin into a classic one.
  ///
  /// In en, this message translates to:
  /// **'Make classic skin'**
  String get skinStudioToClassic;

  /// Heading of the question shown before a skin is converted.
  ///
  /// In en, this message translates to:
  /// **'Change the kind of skin?'**
  String get skinStudioConvertTitle;

  /// Explains that converting makes a new skin.
  ///
  /// In en, this message translates to:
  /// **'Your skin is not changed. The converted skin opens as a new, unsaved skin.'**
  String get skinStudioConvertKeeps;

  /// Heading of the list of reasons a modern skin cannot be converted.
  ///
  /// In en, this message translates to:
  /// **'This skin can’t become a classic skin:'**
  String get skinStudioConvertRefused;

  /// Button that does the conversion.
  ///
  /// In en, this message translates to:
  /// **'Convert'**
  String get skinStudioConvert;

  /// Button that closes a list of reasons.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get skinStudioClose;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It is already that kind of skin.'**
  String get skinStudioBlockerWrongKind;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It has no skin.xml.'**
  String get skinStudioBlockerNoSkinXml;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It has scripts, which classic skins can’t run.'**
  String get skinStudioBlockerScripts;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'A file it names is missing.'**
  String get skinStudioBlockerMissingFile;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It has an element classic skins don’t have.'**
  String get skinStudioBlockerElement;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'An element has a setting classic skins can’t express.'**
  String get skinStudioBlockerAttribute;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It has a window classic skins don’t have.'**
  String get skinStudioBlockerUnknownWindow;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It defines a window twice.'**
  String get skinStudioBlockerDuplicateWindow;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'It has no main window.'**
  String get skinStudioBlockerNoMainWindow;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'A window has more than the one classic layout.'**
  String get skinStudioBlockerExtraLayout;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'A window is not the classic size.'**
  String get skinStudioBlockerWindowSize;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'A bitmap is not one of the classic skin’s, or is not where the classic one is.'**
  String get skinStudioBlockerBitmap;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'Two files stand for one classic bitmap.'**
  String get skinStudioBlockerAmbiguousSheet;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'A part of a window differs from the classic one.'**
  String get skinStudioBlockerMismatch;

  /// Reason a conversion is refused.
  ///
  /// In en, this message translates to:
  /// **'A part of a classic window is missing.'**
  String get skinStudioBlockerMissingElement;

  /// How many times larger than life an image is shown.
  ///
  /// In en, this message translates to:
  /// **'{zoom}×'**
  String skinStudioZoom(int zoom);

  /// One reason a conversion is refused, after the file it is about.
  ///
  /// In en, this message translates to:
  /// **'{path}: {reason}'**
  String skinStudioBlocker(String path, String reason);

  /// How much of the skin a conversion keeps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file or part kept} other{{count} files and parts kept}}'**
  String skinStudioReportKept(int count);

  /// How much of the skin a conversion leaves out, before the list of them.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing is dropped.} =1{1 item is dropped:} other{{count} items are dropped:}}'**
  String skinStudioReportDropped(int count);

  /// How much a conversion adds to the skin.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file or part made} other{{count} files and parts made}}'**
  String skinStudioReportGenerated(int count);

  /// Tool that marks which pixel of a cursor is the pointer's position.
  ///
  /// In en, this message translates to:
  /// **'Set hotspot'**
  String get skinStudioToolHotspot;

  /// Button and heading of the list of the skin's cursors.
  ///
  /// In en, this message translates to:
  /// **'Cursors'**
  String get skinStudioCursors;

  /// Button that makes a new cursor file.
  ///
  /// In en, this message translates to:
  /// **'New cursor'**
  String get skinStudioNewCursor;

  /// Said of a cursor slot the skin has no file for.
  ///
  /// In en, this message translates to:
  /// **'Not in the skin'**
  String get skinStudioCursorMissing;

  /// Button that makes an animated cursor from a still one.
  ///
  /// In en, this message translates to:
  /// **'Make animated'**
  String get skinStudioMakeAnimated;

  /// Said when a picked file cannot become a cursor picture.
  ///
  /// In en, this message translates to:
  /// **'That picture can’t be used in a cursor. Use a PNG or GIF up to 256 by 256; a strip must hold square frames.'**
  String get skinStudioImportFailed;

  /// Button that copies the shown frame of an animated cursor.
  ///
  /// In en, this message translates to:
  /// **'Duplicate frame'**
  String get skinStudioDuplicateFrame;

  /// Button that deletes the shown frame.
  ///
  /// In en, this message translates to:
  /// **'Remove frame'**
  String get skinStudioRemoveFrame;

  /// Button that moves the shown frame toward the start.
  ///
  /// In en, this message translates to:
  /// **'Move frame earlier'**
  String get skinStudioFrameEarlier;

  /// Button that moves the shown frame toward the end.
  ///
  /// In en, this message translates to:
  /// **'Move frame later'**
  String get skinStudioFrameLater;

  /// Button that takes back adding, removing, moving or timing a frame.
  ///
  /// In en, this message translates to:
  /// **'Undo frame change'**
  String get skinStudioUndoFrames;

  /// Label of the box for how long a frame shows.
  ///
  /// In en, this message translates to:
  /// **'Time in 1/60 s'**
  String get skinStudioFrameTime;

  /// Toggle that shows the frame before faintly under the one drawn.
  ///
  /// In en, this message translates to:
  /// **'Onion skin'**
  String get skinStudioOnionSkin;

  /// Name of a frame of an animated cursor.
  ///
  /// In en, this message translates to:
  /// **'Frame {number}'**
  String skinStudioFrame(int number);

  /// Where a cursor's pointer position is.
  ///
  /// In en, this message translates to:
  /// **'Hotspot {x}, {y}'**
  String skinStudioHotspot(int x, int y);

  /// Button and heading of the script debugger.
  ///
  /// In en, this message translates to:
  /// **'Debugger'**
  String get skinStudioDebugger;

  /// Debugger button that lets a stopped script run on.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get skinStudioResume;

  /// Debugger button that runs one statement.
  ///
  /// In en, this message translates to:
  /// **'Step over'**
  String get skinStudioStepOver;

  /// Debugger button that goes into a function.
  ///
  /// In en, this message translates to:
  /// **'Step into'**
  String get skinStudioStepInto;

  /// Debugger button that runs to the end of the function.
  ///
  /// In en, this message translates to:
  /// **'Step out'**
  String get skinStudioStepOut;

  /// Button: stops playing the frames.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get skinStudioPause;

  /// Debugger state while nothing is stopped.
  ///
  /// In en, this message translates to:
  /// **'Scripts are running.'**
  String get skinStudioDebugRunning;

  /// Debugger state while no skin with scripts is on.
  ///
  /// In en, this message translates to:
  /// **'Preview the skin to debug its scripts.'**
  String get skinStudioDebugIdle;

  /// Heading of the functions a stopped script is inside.
  ///
  /// In en, this message translates to:
  /// **'Call stack'**
  String get skinStudioCallStack;

  /// Heading of the variables of the chosen function.
  ///
  /// In en, this message translates to:
  /// **'Local variables'**
  String get skinStudioLocals;

  /// Heading of the script's global variables.
  ///
  /// In en, this message translates to:
  /// **'Global variables'**
  String get skinStudioGlobals;

  /// Heading of the variables the user keeps an eye on.
  ///
  /// In en, this message translates to:
  /// **'Watches'**
  String get skinStudioWatches;

  /// Hint of the box that adds a watch.
  ///
  /// In en, this message translates to:
  /// **'Variable to watch'**
  String get skinStudioAddWatch;

  /// Shown for a watched variable that has no value now.
  ///
  /// In en, this message translates to:
  /// **'not available'**
  String get skinStudioNoValue;

  /// Heading of the places a script stops at.
  ///
  /// In en, this message translates to:
  /// **'Breakpoints'**
  String get skinStudioBreakpoints;

  /// Button that removes a watch or breakpoint.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get skinStudioRemove;

  /// Where a script is stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped at {file}, line {line}'**
  String skinStudioPausedAt(String file, int line);

  /// Which script is stopped, when the line is unknown.
  ///
  /// In en, this message translates to:
  /// **'Stopped in {script}'**
  String skinStudioPausedIn(String script);

  /// Button that brings pictures into a cursor.
  ///
  /// In en, this message translates to:
  /// **'Import PNG or GIF'**
  String get skinStudioImportImages;

  /// Button that splits one picture of side-by-side frames into cursor frames.
  ///
  /// In en, this message translates to:
  /// **'Import sprite strip'**
  String get skinStudioImportStrip;

  /// Button that brings a cursor file into the skin.
  ///
  /// In en, this message translates to:
  /// **'Import cursor file'**
  String get skinStudioImportCursor;

  /// Said when a picked file is not a cursor.
  ///
  /// In en, this message translates to:
  /// **'That file isn’t a cursor that can be read.'**
  String get skinStudioCursorUnreadable;

  /// Drawing tool for a straight line.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get skinStudioToolLine;

  /// Drawing tool for the outline of a rectangle.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get skinStudioToolRectangle;

  /// Button that lists the parts of a skin a cursor can be given to.
  ///
  /// In en, this message translates to:
  /// **'Choose where it’s used'**
  String get skinStudioAssignCursor;

  /// Heading of the list of parts of a skin, after the cursor file.
  ///
  /// In en, this message translates to:
  /// **'Use {file} over:'**
  String skinStudioUsedBy(String file);

  /// Said when a skin has nothing a cursor can be given to.
  ///
  /// In en, this message translates to:
  /// **'No element of the skin has an id yet.'**
  String get skinStudioNoTargets;

  /// Status and console line when a skin has errors and is not exported.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 problem blocks export} other{{count} problems block export}}'**
  String skinStudioExportBlocked(int count);

  /// A problem: a modern skin lacks its main file.
  ///
  /// In en, this message translates to:
  /// **'The skin has no skin.xml'**
  String get skinStudioIssueNoSkinXml;

  /// A problem: a misplaced XML declaration.
  ///
  /// In en, this message translates to:
  /// **'The <?xml …?> line can only be at the start of the file'**
  String get skinStudioIssueXmlDeclaration;

  /// A problem: two root elements.
  ///
  /// In en, this message translates to:
  /// **'<{name}> is a second outermost element; skin.xml can have only one'**
  String skinStudioIssueXmlSecondRoot(String name);

  /// A problem: an XML element left open.
  ///
  /// In en, this message translates to:
  /// **'<{name}> is never closed'**
  String skinStudioIssueXmlUnclosed(String name);

  /// A problem: a closing tag with no opening one.
  ///
  /// In en, this message translates to:
  /// **'</{name}> closes an element that isn\'t open'**
  String skinStudioIssueXmlUnopened(String name);

  /// A problem: unfinished XML markup.
  ///
  /// In en, this message translates to:
  /// **'This tag or comment is never finished'**
  String get skinStudioIssueXmlUnterminated;

  /// A problem: a file the skin's XML names is missing.
  ///
  /// In en, this message translates to:
  /// **'{file} is named but is not there'**
  String skinStudioIssueMissingFile(String file);

  /// A problem: a script was never compiled.
  ///
  /// In en, this message translates to:
  /// **'This script has no compiled {file}'**
  String skinStudioIssueNotCompiled(String file);

  /// A problem: a classic skin has a bitmap of an unknown name.
  ///
  /// In en, this message translates to:
  /// **'The player has no use for {file}'**
  String skinStudioIssueUnused(String file);

  /// A problem: a classic skin is empty.
  ///
  /// In en, this message translates to:
  /// **'The skin has no files'**
  String get skinStudioIssueEmpty;

  /// A problem: the skin lacks a name.
  ///
  /// In en, this message translates to:
  /// **'The skin has no name'**
  String get skinStudioIssueNoName;

  /// A problem: a bitmap is smaller than what the player draws from it. Sizes are like 275x116.
  ///
  /// In en, this message translates to:
  /// **'{file} is {found}, too small for the player (usually {size})'**
  String skinStudioIssueTooSmall(String file, String found, String size);

  /// A problem: a bitmap is smaller than usual. Sizes are like 275x116.
  ///
  /// In en, this message translates to:
  /// **'{file} is {found}, so some parts are missing (usually {size})'**
  String skinStudioIssueIncomplete(String file, String found, String size);

  /// A problem: a bitmap file is damaged or not an image.
  ///
  /// In en, this message translates to:
  /// **'{file} cannot be read as an image'**
  String skinStudioIssueUnreadable(String file);

  /// A problem: a script was changed after it was compiled.
  ///
  /// In en, this message translates to:
  /// **'{file} is out of date: compile the script again'**
  String skinStudioIssueOutOfDate(String file);

  /// Hint of the field to search a file.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get skinStudioFind;

  /// Hint of the field with the replacement.
  ///
  /// In en, this message translates to:
  /// **'Replace with'**
  String get skinStudioReplaceWith;

  /// Button that replaces the match stood on.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get skinStudioReplace;

  /// Button that replaces every match.
  ///
  /// In en, this message translates to:
  /// **'Replace all'**
  String get skinStudioReplaceAll;

  /// Button to the next match of a search.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get skinStudioFindNext;

  /// Button to the match before.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get skinStudioFindPrevious;

  /// Toggle: capitals must match in a search.
  ///
  /// In en, this message translates to:
  /// **'Match case'**
  String get skinStudioMatchCase;

  /// Said when a search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get skinStudioNoMatches;

  /// Which match of a search is stood on.
  ///
  /// In en, this message translates to:
  /// **'{current} of {total}'**
  String skinStudioMatchCount(int current, int total);

  /// Button that shows the layers of a picture.
  ///
  /// In en, this message translates to:
  /// **'Layers'**
  String get skinStudioLayers;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add layer'**
  String get skinStudioAddLayer;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Remove layer'**
  String get skinStudioRemoveLayer;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Move layer up'**
  String get skinStudioLayerUp;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Move layer down'**
  String get skinStudioLayerDown;

  /// Name of the picture's first layer.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get skinStudioBackgroundLayer;

  /// Name given to a new layer.
  ///
  /// In en, this message translates to:
  /// **'Layer {number}'**
  String skinStudioLayerName(int number);

  /// Value of a layer's opacity slider.
  ///
  /// In en, this message translates to:
  /// **'Opacity {percent}%'**
  String skinStudioOpacity(int percent);

  /// No description provided for @skinStudioPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This skin cannot be drawn here'**
  String get skinStudioPreviewUnavailable;

  /// No description provided for @skinStudioRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get skinStudioRefresh;

  /// No description provided for @skinStudioOpenInTab.
  ///
  /// In en, this message translates to:
  /// **'Open in a tab'**
  String get skinStudioOpenInTab;

  /// No description provided for @skinStudioOpenInTabNamed.
  ///
  /// In en, this message translates to:
  /// **'Open in a tab: {panel}'**
  String skinStudioOpenInTabNamed(String panel);

  /// No description provided for @skinStudioFileHasErrors.
  ///
  /// In en, this message translates to:
  /// **'This file has errors'**
  String get skinStudioFileHasErrors;

  /// The Problems tab when there are problems.
  ///
  /// In en, this message translates to:
  /// **'Problems ({count})'**
  String skinStudioProblemsCount(int count);

  /// The tab listing where a name is used.
  ///
  /// In en, this message translates to:
  /// **'References'**
  String get skinStudioReferencesTab;

  /// Collapses the bottom panel to its tabs.
  ///
  /// In en, this message translates to:
  /// **'Hide the panel'**
  String get skinStudioCollapsePanel;

  /// Opens the collapsed bottom panel.
  ///
  /// In en, this message translates to:
  /// **'Show the panel'**
  String get skinStudioExpandPanel;

  /// Screen reader label of the bar that resizes a panel.
  ///
  /// In en, this message translates to:
  /// **'Resize the panel'**
  String get skinStudioResizePanel;

  /// Button that zooms a picture to fit the space.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get skinStudioZoomFit;

  /// Menu entry that makes a script file.
  ///
  /// In en, this message translates to:
  /// **'New Maki script'**
  String get skinStudioNewScript;

  /// Menu entry that makes an XML file.
  ///
  /// In en, this message translates to:
  /// **'New XML file'**
  String get skinStudioNewXml;

  /// Menu entry and button that make a file.
  ///
  /// In en, this message translates to:
  /// **'New file'**
  String get skinStudioNewFile;

  /// Menu entry that brings font files into a modern skin.
  ///
  /// In en, this message translates to:
  /// **'Add font…'**
  String get skinStudioAddFont;

  /// Menu entry that makes a readme file.
  ///
  /// In en, this message translates to:
  /// **'New readme'**
  String get skinStudioNewReadme;

  /// Menu entry that makes a license file.
  ///
  /// In en, this message translates to:
  /// **'New license'**
  String get skinStudioNewLicense;

  /// Console line after a font is added.
  ///
  /// In en, this message translates to:
  /// **'Added {path} and declared it in skin.xml.'**
  String skinStudioFontAdded(String path);

  /// Console line for a file that cannot be added as a font.
  ///
  /// In en, this message translates to:
  /// **'{name} is not a TrueType or OpenType font.'**
  String skinStudioNotAFont(String name);

  /// Console line when fonts are dropped on a classic skin.
  ///
  /// In en, this message translates to:
  /// **'Only a modern skin can have its own fonts.'**
  String get skinStudioFontsModernOnly;

  /// Console line after an export, naming the files not packed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Left out 1 unused file: {files}} other{Left out {count} unused files: {files}}}'**
  String skinStudioLeftOut(int count, String files);

  /// Menu entry that copies a file beside itself.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get skinStudioDuplicate;

  /// Menu entry and button that rename a file.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get skinStudioRename;

  /// Menu entry that copies a file to paste.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get skinStudioCopyFile;

  /// Menu entry that pastes the copied file.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get skinStudioPasteFile;

  /// Menu entry and button that delete a file.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get skinStudioDelete;

  /// Label of the field for a new file's path.
  ///
  /// In en, this message translates to:
  /// **'Name, with folders separated by /'**
  String get skinStudioFilePath;

  /// Button that makes the named file.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get skinStudioCreate;

  /// Asks before a file is deleted.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String skinStudioDeleteTitle(String name);

  /// Says what deleting a file means.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be undone in the studio.'**
  String get skinStudioDeleteBody;

  /// Why a file was not made or renamed.
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t be used: it is taken or not a file name.'**
  String skinStudioNameTaken(String name);

  /// Heading of the color picker.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get skinStudioColor;

  /// Color picker mode: hue and saturation on a wheel.
  ///
  /// In en, this message translates to:
  /// **'Wheel'**
  String get skinStudioColorWheel;

  /// Color picker mode: squares of colors.
  ///
  /// In en, this message translates to:
  /// **'Swatches'**
  String get skinStudioSwatches;

  /// Color picker mode: red, green and blue.
  ///
  /// In en, this message translates to:
  /// **'RGB'**
  String get skinStudioRgb;

  /// Color picker mode: hue, saturation and lightness.
  ///
  /// In en, this message translates to:
  /// **'HSL'**
  String get skinStudioHsl;

  /// Color picker mode: hue, saturation and value.
  ///
  /// In en, this message translates to:
  /// **'HSV'**
  String get skinStudioHsv;

  /// A part of a color, on a slider.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get skinStudioRed;

  /// A part of a color, on a slider.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get skinStudioGreen;

  /// A part of a color, on a slider.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get skinStudioBlue;

  /// Slider.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get skinStudioHue;

  /// Slider.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get skinStudioSaturation;

  /// Slider.
  ///
  /// In en, this message translates to:
  /// **'Lightness'**
  String get skinStudioLightness;

  /// A part of a color, on a slider.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get skinStudioValue;

  /// A color slider's name and number.
  ///
  /// In en, this message translates to:
  /// **'{name}: {value}'**
  String skinStudioColorPart(String name, int value);

  /// Command that puts a picture from a file in the one being drawn, as a layer.
  ///
  /// In en, this message translates to:
  /// **'Place image...'**
  String get skinStudioPlaceImage;

  /// Layer styles: Bevel and emboss.
  ///
  /// In en, this message translates to:
  /// **'Bevel and emboss'**
  String get skinStudioEffectBevel;

  /// Layer styles: Stroke.
  ///
  /// In en, this message translates to:
  /// **'Stroke'**
  String get skinStudioEffectStroke;

  /// Layer styles: Inner shadow.
  ///
  /// In en, this message translates to:
  /// **'Inner shadow'**
  String get skinStudioEffectInnerShadow;

  /// Layer styles: Inner glow.
  ///
  /// In en, this message translates to:
  /// **'Inner glow'**
  String get skinStudioEffectInnerGlow;

  /// Layer styles: Satin.
  ///
  /// In en, this message translates to:
  /// **'Satin'**
  String get skinStudioEffectSatin;

  /// Layer styles: Color overlay.
  ///
  /// In en, this message translates to:
  /// **'Color overlay'**
  String get skinStudioEffectColorOverlay;

  /// Layer styles: Gradient overlay.
  ///
  /// In en, this message translates to:
  /// **'Gradient overlay'**
  String get skinStudioEffectGradientOverlay;

  /// Layer styles: Outer glow.
  ///
  /// In en, this message translates to:
  /// **'Outer glow'**
  String get skinStudioEffectOuterGlow;

  /// Layer styles: Drop shadow.
  ///
  /// In en, this message translates to:
  /// **'Drop shadow'**
  String get skinStudioEffectDropShadow;

  /// Layer styles: From.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get skinStudioGradientFrom;

  /// Layer styles: Highlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get skinStudioBevelLight;

  /// Layer styles: Shadow.
  ///
  /// In en, this message translates to:
  /// **'Shadow'**
  String get skinStudioBevelShade;

  /// Layer styles: To.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get skinStudioGradientTo;

  /// Layer styles: Angle.
  ///
  /// In en, this message translates to:
  /// **'Angle'**
  String get skinStudioEffectAngle;

  /// Layer styles: Distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get skinStudioEffectDistance;

  /// Layer styles: Size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get skinStudioEffectSize;

  /// Layer styles: Spread.
  ///
  /// In en, this message translates to:
  /// **'Spread'**
  String get skinStudioEffectSpread;

  /// Layer styles: Position.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get skinStudioStrokePosition;

  /// Layer styles: Outside.
  ///
  /// In en, this message translates to:
  /// **'Outside'**
  String get skinStudioStrokeOutside;

  /// Layer styles: Inside.
  ///
  /// In en, this message translates to:
  /// **'Inside'**
  String get skinStudioStrokeInside;

  /// Layer styles: Center.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get skinStudioStrokeCenter;

  /// Layer styles: OK.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get skinStudioOk;

  /// Layer styles: Layer style.
  ///
  /// In en, this message translates to:
  /// **'Layer style'**
  String get skinStudioLayerStyle;

  /// Layer styles: Layer style.
  ///
  /// In en, this message translates to:
  /// **'Layer style...'**
  String get skinStudioLayerStyleCommand;

  /// Layer styles: Copy layer style.
  ///
  /// In en, this message translates to:
  /// **'Copy layer style'**
  String get skinStudioCopyStyle;

  /// Layer styles: Paste layer style.
  ///
  /// In en, this message translates to:
  /// **'Paste layer style'**
  String get skinStudioPasteStyle;

  /// Layer styles: Clear layer style.
  ///
  /// In en, this message translates to:
  /// **'Clear layer style'**
  String get skinStudioClearStyle;

  /// Layer styles: Effects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get skinStudioEffects;

  /// Layer styles: Show all effects.
  ///
  /// In en, this message translates to:
  /// **'Show all effects'**
  String get skinStudioShowAllEffects;

  /// Layer styles: Hide all effects.
  ///
  /// In en, this message translates to:
  /// **'Hide all effects'**
  String get skinStudioHideAllEffects;

  /// Layer styles: Expand effects.
  ///
  /// In en, this message translates to:
  /// **'Expand effects'**
  String get skinStudioExpandEffects;

  /// Layer styles: Collapse effects.
  ///
  /// In en, this message translates to:
  /// **'Collapse effects'**
  String get skinStudioCollapseEffects;

  /// Layer styles: a toggle of one effect.
  ///
  /// In en, this message translates to:
  /// **'Turn on {name}'**
  String skinStudioTurnOnEffect(String name);

  /// Layer styles: a toggle of one effect.
  ///
  /// In en, this message translates to:
  /// **'Turn off {name}'**
  String skinStudioTurnOffEffect(String name);

  /// Layer styles: a toggle of one effect.
  ///
  /// In en, this message translates to:
  /// **'Show {name}'**
  String skinStudioShowEffect(String name);

  /// Layer styles: a toggle of one effect.
  ///
  /// In en, this message translates to:
  /// **'Hide {name}'**
  String skinStudioHideEffect(String name);

  /// The color used before.
  ///
  /// In en, this message translates to:
  /// **'Previous color'**
  String get skinStudioPreviousColor;

  /// Heading of the colors used lately.
  ///
  /// In en, this message translates to:
  /// **'Recently used'**
  String get skinStudioRecentColors;

  /// Heading of the colors of the shown picture.
  ///
  /// In en, this message translates to:
  /// **'In this picture'**
  String get skinStudioPictureColors;

  /// Name of the drawing tools' toolbar.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get skinStudioTools;

  /// Name of the toolbar with undo, copy and the panels.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get skinStudioActions;

  /// Name of the zoom toolbar.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get skinStudioZoomBar;

  /// What a toolbar's or panel's drag handle does.
  ///
  /// In en, this message translates to:
  /// **'Move {name}'**
  String skinStudioMoveNamed(String name);

  /// Button that switches a floating toolbar between across and down.
  ///
  /// In en, this message translates to:
  /// **'Turn the toolbar'**
  String get skinStudioTurnToolbar;

  /// Heading of the panel with the picture at its real size.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get skinStudioPicturePreview;

  /// The color drawn with.
  ///
  /// In en, this message translates to:
  /// **'Foreground color'**
  String get skinStudioForegroundColor;

  /// The color behind, left by erasing.
  ///
  /// In en, this message translates to:
  /// **'Background color'**
  String get skinStudioBackgroundColor;

  /// Button that swaps foreground and background.
  ///
  /// In en, this message translates to:
  /// **'Swap colors (X)'**
  String get skinStudioSwapColors;

  /// Button that goes back to the first colors.
  ///
  /// In en, this message translates to:
  /// **'Black and white (D)'**
  String get skinStudioDefaultColors;

  /// Button that hides a layer.
  ///
  /// In en, this message translates to:
  /// **'Hide layer'**
  String get skinStudioHideLayer;

  /// Button that shows a hidden layer.
  ///
  /// In en, this message translates to:
  /// **'Show layer'**
  String get skinStudioShowLayer;

  /// Menu entry: shapes are filled in.
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get skinStudioFilledShapes;

  /// A shape tool.
  ///
  /// In en, this message translates to:
  /// **'Rounded rectangle'**
  String get skinStudioShapeRounded;

  /// A shape tool.
  ///
  /// In en, this message translates to:
  /// **'Ellipse'**
  String get skinStudioShapeEllipse;

  /// A shape tool.
  ///
  /// In en, this message translates to:
  /// **'Triangle'**
  String get skinStudioShapeTriangle;

  /// A shape tool.
  ///
  /// In en, this message translates to:
  /// **'Hexagon'**
  String get skinStudioShapeHexagon;

  /// No description provided for @skinStudioExampleSong.
  ///
  /// In en, this message translates to:
  /// **'Ampersand - First Light'**
  String get skinStudioExampleSong;

  /// No description provided for @skinStudioExampleSecondSong.
  ///
  /// In en, this message translates to:
  /// **'The Test Signals - Sine of Life'**
  String get skinStudioExampleSecondSong;

  /// No description provided for @skinStudioExampleThirdSong.
  ///
  /// In en, this message translates to:
  /// **'Placeholder - Untitled Waltz'**
  String get skinStudioExampleThirdSong;

  /// No description provided for @skinStudioHideFiles.
  ///
  /// In en, this message translates to:
  /// **'Hide the files'**
  String get skinStudioHideFiles;

  /// No description provided for @skinStudioShowFiles.
  ///
  /// In en, this message translates to:
  /// **'Show the files'**
  String get skinStudioShowFiles;

  /// Menu entry that renames a layer or group.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get skinStudioRenameLayer;

  /// Locks a layer against changes.
  ///
  /// In en, this message translates to:
  /// **'Lock layer'**
  String get skinStudioLockLayer;

  /// Unlocks a locked layer.
  ///
  /// In en, this message translates to:
  /// **'Unlock layer'**
  String get skinStudioUnlockLayer;

  /// Menu entry that groups the picked layers.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get skinStudioGroupLayers;

  /// Menu entry that takes a layer group apart.
  ///
  /// In en, this message translates to:
  /// **'Ungroup'**
  String get skinStudioUngroup;

  /// Title of the panel with the selected object's numbers and colors.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get skinStudioProperties;

  /// Distance from the picture's left edge.
  ///
  /// In en, this message translates to:
  /// **'X'**
  String get skinStudioPropertyX;

  /// Distance from the picture's top edge.
  ///
  /// In en, this message translates to:
  /// **'Y'**
  String get skinStudioPropertyY;

  /// Width of a shape.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get skinStudioPropertyWidth;

  /// Height of a shape.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get skinStudioPropertyHeight;

  /// How far a shape is turned, in degrees.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get skinStudioPropertyRotation;

  /// Width of a shape's outline in pixels.
  ///
  /// In en, this message translates to:
  /// **'Stroke width'**
  String get skinStudioPropertyStrokeWidth;

  /// Color of a shape's outline.
  ///
  /// In en, this message translates to:
  /// **'Stroke'**
  String get skinStudioPropertyStroke;

  /// Color inside a shape.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get skinStudioPropertyFill;

  /// Where a gradient starts, from the left.
  ///
  /// In en, this message translates to:
  /// **'Start X'**
  String get skinStudioPropertyStartX;

  /// Where a gradient starts, from the top.
  ///
  /// In en, this message translates to:
  /// **'Start Y'**
  String get skinStudioPropertyStartY;

  /// Where a gradient ends, from the left.
  ///
  /// In en, this message translates to:
  /// **'End X'**
  String get skinStudioPropertyEndX;

  /// Where a gradient ends, from the top.
  ///
  /// In en, this message translates to:
  /// **'End Y'**
  String get skinStudioPropertyEndY;

  /// Color a gradient starts with.
  ///
  /// In en, this message translates to:
  /// **'Start color'**
  String get skinStudioPropertyStartColor;

  /// Color a gradient ends with.
  ///
  /// In en, this message translates to:
  /// **'End color'**
  String get skinStudioPropertyEndColor;

  /// How far one corner of a shape is rounded.
  ///
  /// In en, this message translates to:
  /// **'Corner {number} radius'**
  String skinStudioPropertyCorner(int number);

  /// Menu item.
  ///
  /// In en, this message translates to:
  /// **'Duplicate layer'**
  String get skinStudioDuplicateLayer;

  /// Menu item: joins a layer with the one under it.
  ///
  /// In en, this message translates to:
  /// **'Merge down'**
  String get skinStudioMergeDown;

  /// Menu item: joins all layers into one.
  ///
  /// In en, this message translates to:
  /// **'Flatten image'**
  String get skinStudioFlatten;

  /// The name of a duplicated layer.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String skinStudioLayerCopy(String name);

  /// Field and command: jumps to a line of a script.
  ///
  /// In en, this message translates to:
  /// **'Go to line'**
  String get skinStudioGoToLine;

  /// Button beside a line number: hides the lines under it.
  ///
  /// In en, this message translates to:
  /// **'Fold block'**
  String get skinStudioFold;

  /// Explains the [Text] section of pledit.txt. The key names stay as they are.
  ///
  /// In en, this message translates to:
  /// **'Colors and font of the playlist. Normal is a track, Current the one playing, NormalBG the background, SelectedBG a selected row. MbFG and MbBG color the text in the video window.'**
  String get skinStudioSectionText;

  /// Explains the [misc] section of pledit.txt.
  ///
  /// In en, this message translates to:
  /// **'Extra options. UseGenNums=1 asks for window title numbers from gen.bmp; Amped does not use it.'**
  String get skinStudioSectionMisc;

  /// Explains the first color of viscolor.txt.
  ///
  /// In en, this message translates to:
  /// **'Color {n}: the background of the visualization.'**
  String skinStudioSectionVisBackground(int n);

  /// Explains the second color of viscolor.txt.
  ///
  /// In en, this message translates to:
  /// **'Color {n}: the grid of dots behind the visualization.'**
  String skinStudioSectionVisDots(int n);

  /// Explains colors 3 to 18 of viscolor.txt, numbered from 1.
  ///
  /// In en, this message translates to:
  /// **'Color {n}: spectrum analyzer bars, row {row} of 16 from the top.'**
  String skinStudioSectionVisSpectrum(int n, int row);

  /// Explains colors 19 to 23 of viscolor.txt, numbered from 1.
  ///
  /// In en, this message translates to:
  /// **'Color {n}: oscilloscope line, step {step} of 5 out from the center.'**
  String skinStudioSectionVisScope(int n, int step);

  /// Explains color 24 of viscolor.txt.
  ///
  /// In en, this message translates to:
  /// **'Color {n}: the peak marks that fall above the spectrum bars.'**
  String skinStudioSectionVisPeaks(int n);

  /// A color swatch beside a line number: opens a color picker.
  ///
  /// In en, this message translates to:
  /// **'Edit color, line {line}'**
  String skinStudioEditColor(int line);

  /// Button beside a line number: shows the hidden lines.
  ///
  /// In en, this message translates to:
  /// **'Unfold block'**
  String get skinStudioUnfold;

  /// Button: plays the frames of an animated cursor.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get skinStudioPlay;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Previous frame'**
  String get skinStudioPreviousFrame;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Next frame'**
  String get skinStudioNextFrame;

  /// Button: puts the frames in the opposite order.
  ///
  /// In en, this message translates to:
  /// **'Reverse frames'**
  String get skinStudioReverseFrames;

  /// Button: appends the frames in reverse.
  ///
  /// In en, this message translates to:
  /// **'Play forward, then back'**
  String get skinStudioPingPong;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Give every frame this time'**
  String get skinStudioTimeAll;

  /// Onion skin setting.
  ///
  /// In en, this message translates to:
  /// **'Frames before'**
  String get skinStudioOnionBefore;

  /// Onion skin setting.
  ///
  /// In en, this message translates to:
  /// **'Frames after'**
  String get skinStudioOnionAfter;

  /// Tab under the editor: search in every file.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get skinStudioSearchTab;

  /// Field hint and command.
  ///
  /// In en, this message translates to:
  /// **'Search all files'**
  String get skinStudioSearchInFiles;

  /// How many matches in how many files.
  ///
  /// In en, this message translates to:
  /// **'{matches} in {files}'**
  String skinStudioSearchCount(int matches, int files);

  /// Question before replacing everywhere.
  ///
  /// In en, this message translates to:
  /// **'Replace {matches} matches in {files} files? This cannot be undone across files.'**
  String skinStudioReplaceInFilesAsk(int matches, int files);

  /// Command and dialog title.
  ///
  /// In en, this message translates to:
  /// **'Rename symbol'**
  String get skinStudioRenameSymbol;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'New name for {name}'**
  String skinStudioRenameSymbolBody(String name);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get skinStudioRenameConfirm;

  /// Menu item and dialog title.
  ///
  /// In en, this message translates to:
  /// **'Hue and saturation'**
  String get skinStudioHueSaturation;

  /// Menu item and dialog title: the foreground color becomes the background color.
  ///
  /// In en, this message translates to:
  /// **'Replace color'**
  String get skinStudioReplaceColor;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get skinStudioApply;

  /// Slider: how far from the color still counts.
  ///
  /// In en, this message translates to:
  /// **'Tolerance'**
  String get skinStudioColorRange;

  /// Label of the layer blend mode list.
  ///
  /// In en, this message translates to:
  /// **'Blend'**
  String get skinStudioBlend;

  /// Blend mode.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get skinStudioBlendNormal;

  /// Blend mode.
  ///
  /// In en, this message translates to:
  /// **'Multiply'**
  String get skinStudioBlendMultiply;

  /// Blend mode.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get skinStudioBlendScreen;

  /// Blend mode.
  ///
  /// In en, this message translates to:
  /// **'Overlay'**
  String get skinStudioBlendOverlay;

  /// Blend mode.
  ///
  /// In en, this message translates to:
  /// **'Darken'**
  String get skinStudioBlendDarken;

  /// Blend mode.
  ///
  /// In en, this message translates to:
  /// **'Lighten'**
  String get skinStudioBlendLighten;

  /// Toggle: drawing is repeated across the middle.
  ///
  /// In en, this message translates to:
  /// **'Mirror left and right'**
  String get skinStudioMirrorX;

  /// Toggle: drawing is repeated across the middle.
  ///
  /// In en, this message translates to:
  /// **'Mirror top and bottom'**
  String get skinStudioMirrorY;

  /// Drawing tool.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get skinStudioToolText;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Text to draw'**
  String get skinStudioText;

  /// Slider.
  ///
  /// In en, this message translates to:
  /// **'Size in pixels'**
  String get skinStudioTextSize;

  /// Command and dialog title.
  ///
  /// In en, this message translates to:
  /// **'Compare with saved'**
  String get skinStudioCompareSaved;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Lines marked - are saved, lines marked + are new.'**
  String get skinStudioCompareBody;

  /// Unit after a frame's time.
  ///
  /// In en, this message translates to:
  /// **'/60 s'**
  String get skinStudioFrameUnit;

  /// Heading of the page shown while no skin is open.
  ///
  /// In en, this message translates to:
  /// **'Skin Studio'**
  String get skinStudioWelcomeTitle;

  /// Heading of the ways to start a skin.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get skinStudioWelcomeStart;

  /// Heading of the skins opened lately.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get skinStudioWelcomeRecent;

  /// Button that starts a classic skin.
  ///
  /// In en, this message translates to:
  /// **'New classic skin'**
  String get skinStudioWelcomeNewClassic;

  /// Button that starts a modern skin.
  ///
  /// In en, this message translates to:
  /// **'New modern skin'**
  String get skinStudioWelcomeNewModern;

  /// Badge on the kind of skin to start with.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get skinStudioWelcomeRecommended;

  /// Badge on the kind of skin that takes more work.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get skinStudioWelcomeAdvanced;

  /// Explains a classic skin.
  ///
  /// In en, this message translates to:
  /// **'Pictures for the player\'s windows, which keep their layout. You draw them in the editor, with no code to write.'**
  String get skinStudioWelcomeClassicBody;

  /// Explains a modern skin.
  ///
  /// In en, this message translates to:
  /// **'Your own windows, shapes and behavior in XML and Maki scripts, starting from Amped Modern.'**
  String get skinStudioWelcomeModernBody;

  /// Note on converting between the kinds of skin.
  ///
  /// In en, this message translates to:
  /// **'A classic skin can be converted to a modern one later. A modern skin cannot be converted back once it uses anything a classic skin lacks.'**
  String get skinStudioWelcomeConversionNote;

  /// Button that opens a skin archive.
  ///
  /// In en, this message translates to:
  /// **'Open a skin file...'**
  String get skinStudioWelcomeOpenFile;

  /// Button that opens a skin from a folder.
  ///
  /// In en, this message translates to:
  /// **'Open a folder...'**
  String get skinStudioWelcomeOpenFolder;

  /// Shown while the list of recent skins is empty.
  ///
  /// In en, this message translates to:
  /// **'Skins you open or save show up here.'**
  String get skinStudioWelcomeNoRecent;

  /// Said of a recent skin whose file is gone.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get skinStudioWelcomeMissing;

  /// Button that drops a skin from the recent list.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from recent skins'**
  String skinStudioWelcomeForget(String name);

  /// Title of the layer style dialog.
  ///
  /// In en, this message translates to:
  /// **'Layer style: {name}'**
  String skinStudioLayerStyleTitle(String name);

  /// Switch that shows the chosen effects on the picture.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get skinStudioPreviewStyle;

  /// Tooltip of the button that takes away a message above the editor.
  ///
  /// In en, this message translates to:
  /// **'Dismiss message'**
  String get skinStudioDismiss;

  /// Said when Place image cannot open the file picked at all.
  ///
  /// In en, this message translates to:
  /// **'Could not open a picture to place.'**
  String get skinStudioPickFailed;

  /// Said when Place image cannot read the file picked.
  ///
  /// In en, this message translates to:
  /// **'Could not place {name}. It is not a picture the studio can read.'**
  String skinStudioPlaceFailed(String name);

  /// Said when a picture's stored layers cannot be read.
  ///
  /// In en, this message translates to:
  /// **'The layers of {name} could not be read, so it opened flattened. Saving it drops them.'**
  String skinStudioLayersUnread(String name);

  /// Said when a skin cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Could not open {name}. It may have been moved, or it is not a skin.'**
  String skinStudioWelcomeOpenFailed(String name);

  /// Name of the menu of files and skins.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get skinStudioMenuFile;

  /// Name of the menu of undo and the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get skinStudioMenuEdit;

  /// Name of the menu about the file shown.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get skinStudioMenuDocument;

  /// Name of the menu of a picture's layers.
  ///
  /// In en, this message translates to:
  /// **'Layer'**
  String get skinStudioMenuLayer;

  /// Name of the menu of the selection.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get skinStudioMenuSelect;

  /// Name of the menu of what is shown.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get skinStudioMenuView;

  /// Name of the menu of panels and splits.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get skinStudioMenuWindow;

  /// Name of the help menu.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get skinStudioMenuHelp;

  /// Name of the menu holding the menus that do not fit.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get skinStudioMenuMore;

  /// Item of the New menu.
  ///
  /// In en, this message translates to:
  /// **'Classic skin'**
  String get skinStudioMenuNewClassic;

  /// Item of the New menu.
  ///
  /// In en, this message translates to:
  /// **'Modern skin'**
  String get skinStudioMenuNewModern;

  /// Menu item that opens a skin folder.
  ///
  /// In en, this message translates to:
  /// **'Open folder...'**
  String get skinStudioOpenFolderCommand;

  /// Menu of skins opened lately.
  ///
  /// In en, this message translates to:
  /// **'Open recent'**
  String get skinStudioOpenRecent;

  /// Menu item that closes the shown tab.
  ///
  /// In en, this message translates to:
  /// **'Close tab'**
  String get skinStudioCloseTabCommand;

  /// Menu item that goes back to the start page.
  ///
  /// In en, this message translates to:
  /// **'Close skin'**
  String get skinStudioCloseSkin;

  /// Menu item that converts the skin to the other kind.
  ///
  /// In en, this message translates to:
  /// **'Convert skin...'**
  String get skinStudioConvertCommand;

  /// Menu item that writes the skin file.
  ///
  /// In en, this message translates to:
  /// **'Export as skin...'**
  String get skinStudioExportCommand;

  /// Menu item that cuts the selection.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get skinStudioCut;

  /// Menu item that transforms the picture's selection.
  ///
  /// In en, this message translates to:
  /// **'Free transform'**
  String get skinStudioFreeTransform;

  /// Menu item that searches the open file.
  ///
  /// In en, this message translates to:
  /// **'Find...'**
  String get skinStudioFindCommand;

  /// Menu item that searches every file.
  ///
  /// In en, this message translates to:
  /// **'Find in files...'**
  String get skinStudioFindInFilesCommand;

  /// Menu item that resizes the picture.
  ///
  /// In en, this message translates to:
  /// **'Canvas size...'**
  String get skinStudioCanvasSizeCommand;

  /// Menu item that adjusts colors.
  ///
  /// In en, this message translates to:
  /// **'Hue and saturation...'**
  String get skinStudioHueSaturationCommand;

  /// Menu item that swaps a color.
  ///
  /// In en, this message translates to:
  /// **'Replace color...'**
  String get skinStudioReplaceColorCommand;

  /// Menu item that adds frames to a cursor.
  ///
  /// In en, this message translates to:
  /// **'Import PNG or GIF...'**
  String get skinStudioImportImagesCommand;

  /// Menu item that adds a strip of frames.
  ///
  /// In en, this message translates to:
  /// **'Import sprite strip...'**
  String get skinStudioImportStripCommand;

  /// Menu of places to jump to.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get skinStudioGoTo;

  /// Item of the Go to menu.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get skinStudioGoToFileItem;

  /// Item of the Go to menu.
  ///
  /// In en, this message translates to:
  /// **'Symbol'**
  String get skinStudioGoToSymbolItem;

  /// Item of the Go to menu.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get skinStudioGoToLineItem;

  /// Item of the Go to menu.
  ///
  /// In en, this message translates to:
  /// **'Definition'**
  String get skinStudioGoToDefinitionItem;

  /// Item of the Go to menu.
  ///
  /// In en, this message translates to:
  /// **'References'**
  String get skinStudioGoToReferencesItem;

  /// Menu item that adds a layer.
  ///
  /// In en, this message translates to:
  /// **'New layer'**
  String get skinStudioNewLayer;

  /// Menu item that renames a layer.
  ///
  /// In en, this message translates to:
  /// **'Rename layer...'**
  String get skinStudioRenameLayerCommand;

  /// Menu of a layer's mask.
  ///
  /// In en, this message translates to:
  /// **'Layer mask'**
  String get skinStudioLayerMask;

  /// Menu item that selects everything.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get skinStudioSelectAll;

  /// Menu item that drops the selection.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get skinStudioDeselect;

  /// Menu item that selects what was not selected.
  ///
  /// In en, this message translates to:
  /// **'Invert selection'**
  String get skinStudioInvertSelection;

  /// Menu item that opens the list of commands.
  ///
  /// In en, this message translates to:
  /// **'Command palette...'**
  String get skinStudioCommandPaletteCommand;

  /// Menu item that shows the tab drawing the skin.
  ///
  /// In en, this message translates to:
  /// **'Skin preview'**
  String get skinStudioSkinPreview;

  /// Menu item that opens the guide to the studio.
  ///
  /// In en, this message translates to:
  /// **'Studio guide'**
  String get skinStudioStudioGuide;

  /// Palette entry for a blend mode.
  ///
  /// In en, this message translates to:
  /// **'Blend: {mode}'**
  String skinStudioBlendNamed(String mode);

  /// Note beside the export button of a skin never exported
  ///
  /// In en, this message translates to:
  /// **'Not exported yet'**
  String get skinStudioNotExported;

  /// Note beside the export button where the skin changed after its export
  ///
  /// In en, this message translates to:
  /// **'Changed since export'**
  String get skinStudioChangedSinceExport;

  /// Tooltip of the export button, and what the first save says
  ///
  /// In en, this message translates to:
  /// **'Saving keeps your project. Export makes the skin file that Amped and other players can use.'**
  String get skinStudioExportHint;

  /// Title of the dialog that softens a selection's edge.
  ///
  /// In en, this message translates to:
  /// **'Feather'**
  String get skinStudioFeather;

  /// Menu item that softens the selection's edge.
  ///
  /// In en, this message translates to:
  /// **'Feather...'**
  String get skinStudioFeatherCommand;

  /// Slider: over how many pixels an edge is softened.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get skinStudioFeatherRadius;

  /// How many pixels the next selection's edge is softened over.
  ///
  /// In en, this message translates to:
  /// **'Feather {amount}'**
  String skinStudioFeatherAmount(int amount);

  /// Button that lowers the feather radius.
  ///
  /// In en, this message translates to:
  /// **'Less feather'**
  String get skinStudioLessFeather;

  /// Button that raises the feather radius.
  ///
  /// In en, this message translates to:
  /// **'More feather'**
  String get skinStudioMoreFeather;

  /// Menu item: give a mask that shows everything.
  ///
  /// In en, this message translates to:
  /// **'Reveal all'**
  String get skinStudioRevealAll;

  /// Menu item: give a mask that hides everything.
  ///
  /// In en, this message translates to:
  /// **'Hide all'**
  String get skinStudioHideAll;

  /// Menu item: give a mask that shows what is selected.
  ///
  /// In en, this message translates to:
  /// **'Reveal selection'**
  String get skinStudioRevealSelection;

  /// Menu item: give a mask that hides what is selected.
  ///
  /// In en, this message translates to:
  /// **'Hide selection'**
  String get skinStudioHideSelection;

  /// Menu item: turn a layer's transparency into its mask.
  ///
  /// In en, this message translates to:
  /// **'From transparency'**
  String get skinStudioFromTransparency;

  /// Menu toggle: whether the mask hides anything.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get skinStudioMaskEnabled;

  /// Menu toggle: whether the mask moves with its layer.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get skinStudioMaskLinked;

  /// Menu item: swap what the mask hides and shows.
  ///
  /// In en, this message translates to:
  /// **'Invert mask'**
  String get skinStudioInvertMask;

  /// Menu item: show the layer only where the one under it does.
  ///
  /// In en, this message translates to:
  /// **'Create clipping mask'**
  String get skinStudioCreateClipping;

  /// Menu item: stop clipping the layer to the one under it.
  ///
  /// In en, this message translates to:
  /// **'Release clipping mask'**
  String get skinStudioReleaseClipping;

  /// Label of a layer's thumbnail.
  ///
  /// In en, this message translates to:
  /// **'Layer pixels'**
  String get skinStudioLayerPixels;

  /// Label of the thumbnail of a group's mask.
  ///
  /// In en, this message translates to:
  /// **'Group mask'**
  String get skinStudioGroupMask;

  /// Button that lets mask and layer move apart.
  ///
  /// In en, this message translates to:
  /// **'Unlink the mask'**
  String get skinStudioUnlinkMask;

  /// Button that moves mask and layer together.
  ///
  /// In en, this message translates to:
  /// **'Link the mask'**
  String get skinStudioLinkMask;

  /// Tool that draws paths of lines and curves.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get skinStudioToolPen;

  /// Button: select what the path encloses.
  ///
  /// In en, this message translates to:
  /// **'Make selection'**
  String get skinStudioPathSelect;

  /// Button: color what the path encloses.
  ///
  /// In en, this message translates to:
  /// **'Fill path'**
  String get skinStudioPathFill;

  /// Button: draw a line along the path.
  ///
  /// In en, this message translates to:
  /// **'Stroke path'**
  String get skinStudioPathStroke;

  /// Button or menu item: mask the layer with the path.
  ///
  /// In en, this message translates to:
  /// **'Add vector mask'**
  String get skinStudioPathMask;

  /// Menu and thumbnail label of a mask drawn as a path.
  ///
  /// In en, this message translates to:
  /// **'Vector mask'**
  String get skinStudioVectorMask;

  /// Menu toggle: the pen works on the vector mask's path.
  ///
  /// In en, this message translates to:
  /// **'Edit with the pen'**
  String get skinStudioEditVectorMask;

  /// Menu item: take the vector mask away.
  ///
  /// In en, this message translates to:
  /// **'Delete vector mask'**
  String get skinStudioDeleteVectorMask;

  /// Command: give a vector mask that shows everything.
  ///
  /// In en, this message translates to:
  /// **'Vector mask revealing all'**
  String get skinStudioVectorRevealAll;

  /// Command: give a vector mask that hides everything.
  ///
  /// In en, this message translates to:
  /// **'Vector mask hiding all'**
  String get skinStudioVectorHideAll;

  /// Menu item: turn the vector mask into a layer mask.
  ///
  /// In en, this message translates to:
  /// **'Rasterize vector mask'**
  String get skinStudioRasterizeVectorMask;

  /// Beside the slider of how opaque a layer is.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get skinStudioOpacityLabel;

  /// Button: delete the picked group with its layers.
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get skinStudioRemoveGroup;

  /// Field: how strongly a mask hides.
  ///
  /// In en, this message translates to:
  /// **'Density %'**
  String get skinStudioMaskDensityLabel;

  /// Field: how soft the edge of a mask is, in pixels.
  ///
  /// In en, this message translates to:
  /// **'Feather'**
  String get skinStudioMaskFeatherLabel;

  /// Notice over the picture while a layer mask is edited.
  ///
  /// In en, this message translates to:
  /// **'Drawing on the mask: black hides, white shows'**
  String get skinStudioDrawingOnMask;

  /// Button and menu item: show the mask by itself in black and white.
  ///
  /// In en, this message translates to:
  /// **'Show mask only'**
  String get skinStudioShowMaskOnly;

  /// Button: go back from the mask to the picture.
  ///
  /// In en, this message translates to:
  /// **'Show the picture'**
  String get skinStudioShowPicture;

  /// Menu item: lay the mask over the picture in red.
  ///
  /// In en, this message translates to:
  /// **'Show mask over the picture'**
  String get skinStudioShowMaskOverlay;

  /// Menu item: stop the mask hiding anything.
  ///
  /// In en, this message translates to:
  /// **'Disable mask'**
  String get skinStudioDisableMask;

  /// Menu item: let the mask hide again.
  ///
  /// In en, this message translates to:
  /// **'Enable mask'**
  String get skinStudioEnableMask;

  /// Tool: paints with a soft-edged round brush.
  ///
  /// In en, this message translates to:
  /// **'Brush'**
  String get skinStudioToolBrush;

  /// Menu item: make the named file a classic skin can have.
  ///
  /// In en, this message translates to:
  /// **'New {name}'**
  String skinStudioNewNamed(String name);

  /// Line on an empty pane, pointing newcomers to the reference.
  ///
  /// In en, this message translates to:
  /// **'New to the studio? The reference explains every file.'**
  String get skinStudioNewToStudio;

  /// Command and button that open a classic skin's windows as one picture to draw across.
  ///
  /// In en, this message translates to:
  /// **'Edit windows together'**
  String get skinStudioEditWindows;

  /// Title of the tab with a classic skin's windows as one picture.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get skinStudioWindowsTab;

  /// Name of the layer of a bitmap that holds what was drawn across the windows.
  ///
  /// In en, this message translates to:
  /// **'Window art'**
  String get skinStudioWindowArtLayer;

  /// Panel that picks which sprites take the art drawn across the windows.
  ///
  /// In en, this message translates to:
  /// **'Sprites'**
  String get skinStudioSprites;

  /// Switch for every sprite at once.
  ///
  /// In en, this message translates to:
  /// **'All sprites'**
  String get skinStudioAllSprites;

  /// Group of a classic skin's main window sprites.
  ///
  /// In en, this message translates to:
  /// **'Main window'**
  String get skinStudioMainWindow;

  /// Group of a classic skin's equalizer sprites.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get skinStudioEqualizerWindow;

  /// Group of a classic skin's playlist sprites.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get skinStudioPlaylistWindow;

  /// Note on a sprite whose one picture is drawn in several places, so it cannot show the art of each.
  ///
  /// In en, this message translates to:
  /// **'Shared by several places'**
  String get skinStudioSharedSprite;
}

class _SkinStudioLocalizationsDelegate
    extends LocalizationsDelegate<SkinStudioLocalizations> {
  const _SkinStudioLocalizationsDelegate();

  @override
  Future<SkinStudioLocalizations> load(Locale locale) {
    return SynchronousFuture<SkinStudioLocalizations>(
      lookupSkinStudioLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_SkinStudioLocalizationsDelegate old) => false;
}

SkinStudioLocalizations lookupSkinStudioLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return SkinStudioLocalizationsEn();
  }

  throw FlutterError(
    'SkinStudioLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
