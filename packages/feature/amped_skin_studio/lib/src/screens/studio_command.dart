/// One thing the command palette can do.
class StudioCommand {
  const StudioCommand(this.label, this.run);

  final String label;
  final void Function() run;
}
