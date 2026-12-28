import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData;

import '../../l10n/words.dart';

/// What an element of a card can be. The names are those of the file.
enum CardElementType {
  panel(Words('Panel'), Words('Add panel here'), ArcaneIcon.square),
  cell(Words('Cell'), Words('Add cell here'), ArcaneIcon.grid2x2),
  slot(Words('Slot'), Words('Add slot here'), ArcaneIcon.box),
  label(Words('Label'), Words('Add label here'), ArcaneIcon.typeIcon);

  const CardElementType(this.title, this.addHere, this.icon);

  final Words title, addHere;
  final IconData icon;

  /// Null for a type that Gloss does not know.
  static CardElementType? of(Object? name) {
    for (final CardElementType type in values) {
      if (type.name == name) return type;
    }
    return null;
  }
}
