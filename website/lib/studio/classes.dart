/// The few class names the studio's script shares with the page.
///
/// The page is styled by typed `Styles` and wears no classes of its own. These
/// are the exceptions: elements the script makes while it runs, and states the
/// script switches on and off. A stylesheet is the only way to give those
/// their looks, so the components' `@css` rules name them from here, and the
/// script reads them from here too.
library;

abstract class StudioClasses {
  /// What the page's root element wears, so that the rules for the studio's
  /// buttons and fields reach only its own.
  static const String root = 'studio';

  /// A line of small print. The script writes some, too.
  static const String hint = 'studio-hint';

  /// A [hint] that the script has switched on.
  static const String active = 'active';

  /// A setting made by the script from the preset: its label, its input and
  /// its value.
  static const String control = 'studio-control';

  /// A [control] whose input is a checkbox, with its label after it.
  static const String check = 'studio-check';

  /// A line of the editor's colored copy of the code, and the same for its
  /// number in the margin.
  static const String line = 'studio-line';

  /// The editor's box while long lines wrap instead of scrolling.
  static const String wrapped = 'studio-wrapped';

  /// A line, or a number in the margin, that has an error.
  static const String bad = 'studio-bad';

  /// Before the name of a kind of token, as in `studio-token-keyword`.
  static const String tokenPrefix = 'studio-token-';

  /// The status line, when the code loads but is close to what a frame may
  /// do...
  static const String warning = 'studio-warning';

  /// ...and when it does not load.
  static const String failed = 'studio-failed';

  /// The preview when it has stopped, so it takes the room its error needs.
  static const String stopped = 'studio-stopped';

  /// The preview when it fills the window.
  static const String maximized = 'studio-maximized';

  /// A button of the editor's toolbar, which slides its label out when it is
  /// pointed at.
  static const String tool = 'studio-tool';

  /// A toolbar button at the far end of the bar, whose label slides out to
  /// the left instead.
  static const String toolEnd = 'studio-tool-end';

  /// The sound and settings drawer, while it is slid out.
  static const String open = 'studio-open';

  /// What the document wears while the studio fills the page.
  static const String expanded = 'studio-expanded';

  /// What the page's root element wears while a file is dragged over the
  /// window.
  static const String dropping = 'studio-dropping';

  /// A toast: the box the script makes for something the studio has to say,
  /// its card, and the parts of the card.
  static const String toast = 'studio-toast';
  static const String toastCard = 'studio-toast-card';
  static const String toastIcon = 'studio-toast-icon';
  static const String toastText = 'studio-toast-text';
  static const String toastClose = 'studio-toast-close';
  static const String toastTrack = 'studio-toast-track';
  static const String toastRing = 'studio-toast-ring';

  /// A toast on its way out, and one that was swiped away, which the script
  /// takes away by itself.
  static const String toastLeaving = 'studio-toast-leaving';
  static const String toastSwiped = 'studio-toast-swiped';

  /// A toast whose time stands still: it is held, or being dragged.
  static const String toastHeld = 'studio-toast-held';

  /// The preview's screen after its height was dragged, which takes the
  /// place of the picture's own proportions.
  static const String resized = 'studio-resized';

  /// A dropdown: its box, the button that opens it, and the list that opens.
  /// The list is a [menu] when a toolbar's button opens it, too.
  static const String dropdown = 'studio-dropdown';
  static const String dropdownTrigger = 'studio-dropdown-trigger';
  static const String menu = 'studio-menu';
}
