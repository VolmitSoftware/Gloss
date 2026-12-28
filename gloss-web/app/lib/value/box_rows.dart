import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../model/gloss_hologram_box.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/specs.dart';
import 'color_row.dart';
import 'inner_rows.dart';

/// The box around a text display: show, padding, border and its two colours.
final class BoxRows extends RowSpec {
  const BoxRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
  });

  static bool _isOn(PropertyContext box) => box.flag(const JsonPath('enabled'));

  static const List<RowSpec> _rows = <RowSpec>[
    SwitchRow(JsonPath('enabled'), Words('Show box')),
    NumberRow(
      JsonPath('padding'),
      Words('Padding'),
      rule: NumberRule(min: 0, max: 64, whole: true),
      shownWhen: _isOn,
    ),
    NumberRow(
      JsonPath('borderWidth'),
      Words('Border width'),
      rule: NumberRule(min: 0, max: 16, whole: true),
      shownWhen: _isOn,
    ),
    ColorRow(
      JsonPath('backgroundArgb'),
      Words('Background'),
      alpha: true,
      shownWhen: _isOn,
    ),
    ColorRow(
      JsonPath('borderArgb'),
      Words('Border color'),
      alpha: true,
      shownWhen: _isOn,
    ),
  ];

  static const Set<String> _known = <String>{
    'enabled',
    'padding',
    'borderWidth',
    'backgroundArgb',
    'borderArgb',
  };

  @override
  Object? fresh(PropertyContext context) => GlossHologramBox().toJson();

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row in _rows) (context.below(path), row),
      ];

  @override
  Widget build(PropertyContext context) {
    final PropertyContext box = context.below(path);
    return WholeRow(
      context,
      this,
      InnerRows(box, <RowSpec>[
        ..._rows,
        ...otherKeys(box, _known),
      ], owner: this),
    );
  }
}
