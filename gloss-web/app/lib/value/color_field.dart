import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/kit_words.dart';
import '../l10n/words.dart';
import '../property/rows/edit_field.dart';
import '../stage/written_color.dart';
import '../state/editor_store.dart';

/// A colour as the file writes it. Text that is no colour, such as an
/// expression, stays a text.
class ColorField extends StatelessWidget {
  const ColorField({
    required this.value,
    required this.onWrite,
    required this.label,
    required this.store,
    this.alpha = false,
    this.id,
    this.placeholder,
    this.locked = false,
    this.onRefused,
    super.key,
  });

  /// Null while nothing is set.
  final String? value;

  /// Null for an emptied field. The answer is why it was not written.
  final String? Function(String? color) onWrite;
  final String label;

  /// The document whose colours are offered.
  final EditorStore store;

  /// Eight digits, the first two for how much shows through.
  final bool alpha;
  final String? id, placeholder;
  final bool locked;
  final ValueChanged<String?>? onRefused;

  static String write(Color color, {required bool alpha}) {
    final String digits = color.value
        .toRadixString(16)
        .padLeft(8, '0')
        .toUpperCase();
    return '#${alpha ? digits : digits.substring(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final String? value = this.value;
    final Color? color = colorOf(value);
    if (value != null && value.isNotEmpty && color == null) {
      return EditField(
        id: id,
        label: label,
        value: value,
        placeholder: placeholder,
        code: true,
        locked: locked,
        whenLeft: true,
        onRefused: onRefused,
        onText: (String text) =>
            onWrite(text.trim().isEmpty ? null : text.trim()),
      );
    }
    return WorkColor(
      id: id,
      label: label,
      value: color,
      alpha: alpha,
      placeholder: placeholder,
      disabled: locked,
      words: KitWords.color,
      swatches: colorSwatches(store),
      onProblem: onRefused,
      onChanged: (Color? next) => onRefused?.call(
        onWrite(next == null ? null : write(next, alpha: alpha)),
      ),
    );
  }
}

final Expando<(int, Set<Color>)> _used = Expando<(int, Set<Color>)>();
final RegExp _color = RegExp('#([0-9a-fA-F]{8}|[0-9a-fA-F]{6})(?![0-9a-fA-F])');

/// The colours that the open document has already, then the ones of the game.
List<WorkSwatch> colorSwatches(EditorStore store) {
  final Set<Color> used = _colorsOf(store);
  return <WorkSwatch>[
    for (final Color color in used) WorkSwatch(color),
    for (final (String id, Words name) in gameColors)
      if (!used.contains(gameColor(id))) WorkSwatch(gameColor(id), name.text),
  ];
}

Set<Color> _colorsOf(EditorStore store) {
  final (int, Set<Color>)? known = _used[store];
  if (known != null && known.$1 == store.documentRevision) return known.$2;
  final Set<Color> found = <Color>{};
  void look(Object? value) {
    if (found.length >= 16) return;
    switch (value) {
      case final String text:
        for (final RegExpMatch match in _color.allMatches(text)) {
          if (found.length >= 16) return;
          if (colorOf(match[0]) case final Color color) found.add(color);
        }
      case final List<Object?> list:
        list.forEach(look);
      case final Map<String, Object?> map:
        map.values.forEach(look);
    }
  }

  look(store.json);
  _used[store] = (store.documentRevision, found);
  return found;
}

/// The colours that the game has names for, by their tags.
const List<(String, Words)> gameColors = <(String, Words)>[
  ('white', Words('White')),
  ('gray', Words('Gray')),
  ('dark_gray', Words('Dark gray')),
  ('black', Words('Black')),
  ('red', Words('Red')),
  ('dark_red', Words('Dark red')),
  ('gold', Words('Gold')),
  ('yellow', Words('Yellow')),
  ('green', Words('Green')),
  ('dark_green', Words('Dark green')),
  ('aqua', Words('Aqua')),
  ('dark_aqua', Words('Dark aqua')),
  ('blue', Words('Blue')),
  ('dark_blue', Words('Dark blue')),
  ('light_purple', Words('Light purple')),
  ('dark_purple', Words('Dark purple')),
];
