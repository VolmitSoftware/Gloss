import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'glyph_parts.dart';
import 'glyph_rows.dart';
import 'glyph_stage.dart';

/// The font of the resource pack: its pictures, its spaces and the pictures of
/// the locator bar.
final class GlyphSpec extends KindSpec {
  const GlyphSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.glyph;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'font',
      label: Words('Font'),
      open: true,
      rows: <RowSpec>[
        TextRow(JsonPath('namespace'), Words('Namespace'), code: true),
        TextRow(JsonPath('font'), Words('Name'), code: true),
      ],
    ),
    for (final PartGroup parts in _parts) partsOnPage(parts),
    const GroupSpec(
      id: 'space',
      label: Words('Space provider'),
      open: true,
      rows: <RowSpec>[
        SwitchRow(JsonPath('space.enabled'), Words('Enabled')),
        SpaceRangeRow(),
      ],
    ),
    inheritanceGroup,
  ]);

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    glyphGroup,
    overlayGroup,
    waypointStyleGroup,
  ];

  @override
  Widget stage(PropertyContext context) => GlyphStage(context);
}
