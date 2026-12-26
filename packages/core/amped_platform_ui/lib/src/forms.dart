import "package:material_ui/material_ui.dart";

import "containers.dart";

/// One named field of a [PlatformFormBox].
class PlatformFormRow {
  const PlatformFormRow(this.label, this.field);

  final String label;
  final Widget field;
}

/// Fields that belong together, in one box, each with its name beside it, or
/// above it where there is no room.
class PlatformFormBox extends StatelessWidget {
  const PlatformFormBox({required this.rows, super.key});

  final List<PlatformFormRow> rows;

  @override
  Widget build(BuildContext context) => PlatformCard(
    margin: EdgeInsets.zero,
    child: PlatformGroupedFields(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 12, endIndent: 12),
            _Row(row, key: ValueKey(row.label)),
          ],
        ],
      ),
    ),
  );
}

/// Tells the fields below that a box already frames them.
class PlatformGroupedFields extends InheritedWidget {
  const PlatformGroupedFields({required super.child, super.key});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlatformGroupedFields>() !=
      null;

  @override
  bool updateShouldNotify(PlatformGroupedFields oldWidget) => false;
}

class _Row extends StatelessWidget {
  const _Row(this.row, {super.key});

  /// The narrowest a row is with the name beside the field.
  static const _sideBySide = 400.0;

  final PlatformFormRow row;

  @override
  Widget build(BuildContext context) {
    // The field carries the name for a screen reader.
    final label = ExcludeSemantics(
      child: Text(row.label, style: Theme.of(context).textTheme.bodyMedium),
    );
    final field = Semantics(label: row.label, child: row.field);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < _sideBySide
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [label, field],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  SizedBox(
                    width: 130,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: label,
                    ),
                  ),
                  Expanded(child: field),
                ],
              ),
      ),
    );
  }
}
