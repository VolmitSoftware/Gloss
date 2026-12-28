import '../../property/json_path.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';

/// How `{bar}` is written, for the kinds that have a health bar.
const GroupRow healthBarRow = GroupRow(
  JsonPath('healthBar'),
  Words('Health bar'),
  <RowSpec>[
    TextRow(JsonPath('healthBar.glyph'), Words('Filled sign'), limit: 64),
    TextRow(JsonPath('healthBar.emptyGlyph'), Words('Empty sign'), limit: 64),
    TextRow(
      JsonPath('healthBar.healthyColor'),
      Words('Healthy color'),
      code: true,
    ),
    TextRow(
      JsonPath('healthBar.warningColor'),
      Words('Warning color'),
      code: true,
    ),
    NumberRow(
      JsonPath('healthBar.warningThreshold'),
      Words('Warning below'),
      rule: _share,
      fallback: .5,
    ),
    TextRow(
      JsonPath('healthBar.criticalColor'),
      Words('Critical color'),
      code: true,
    ),
    NumberRow(
      JsonPath('healthBar.criticalThreshold'),
      Words('Critical below'),
      rule: _share,
      fallback: .25,
    ),
    TextRow(
      JsonPath('healthBar.damageColor'),
      Words('Lost health color'),
      code: true,
    ),
    TextRow(JsonPath('healthBar.emptyColor'), Words('Empty color'), code: true),
    NumberRow(
      JsonPath('healthBar.decimals'),
      Words('Decimals'),
      rule: NumberRule(min: 0, max: 6, whole: true),
      fallback: 1,
    ),
  ],
  advanced: true,
);

const NumberRule _share = NumberRule(min: 0, max: 1, step: .05, decimals: 2);
