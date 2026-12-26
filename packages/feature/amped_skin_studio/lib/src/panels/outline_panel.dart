import "package:amped_maki/amped_maki_core.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// What the open script declares: its globals, functions, handlers, classes
/// and defines, in the order of the text. A tap goes there.
class OutlinePanel extends StatelessWidget {
  const OutlinePanel({required this.symbols, required this.onGoTo, super.key});

  final List<MakiSymbol> symbols;
  final void Function(String path, int line, int column) onGoTo;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Text(
            l10n.skinStudioOutline,
            style: theme.textTheme.labelLarge,
          ),
        ),
        Expanded(
          child: symbols.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(l10n.skinStudioNoOutline),
                )
              : ListView.builder(
                  itemCount: symbols.length,
                  itemBuilder: (context, i) {
                    final symbol = symbols[i];
                    return PlatformListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: PlatformGlyph(
                        switch (symbol.kind) {
                          MakiSymbolKind.function => Icons.functions,
                          MakiSymbolKind.handler => Icons.bolt_outlined,
                          MakiSymbolKind.classAlias => Icons.category_outlined,
                          MakiSymbolKind.define => Icons.tag,
                          _ => Icons.data_object,
                        },
                        size: 16,
                      ),
                      title: Text(symbol.name, overflow: TextOverflow.ellipsis),
                      onTap: () =>
                          onGoTo(symbol.path, symbol.line, symbol.column),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
