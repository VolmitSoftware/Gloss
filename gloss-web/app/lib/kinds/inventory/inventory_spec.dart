import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../../model/gloss_inventory.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'chest_play.dart';
import 'chest_stage.dart';
import 'chest_window.dart';
import 'inventory_parts.dart';
import 'mask_row.dart';

/// A chest that players click in.
final class InventorySpec extends KindSpec {
  const InventorySpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.inventory;

  @override
  GlossTextExpressionSamples textSamples(PropertyContext part) =>
      part.session.sample.texts(
        names: part.workspace.store.workspaceNames,
        more: switch (part.workspace.store.inventoryDoc?.list) {
          final GlossInventoryList list when part.part == listPart =>
            ChestWindow.firstOf(list, part.session.sample.condition()),
          _ => const <String, Object>{},
        },
      );

  @override
  PageSpec get page => const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'window',
      label: Words('Window'),
      open: true,
      rows: <RowSpec>[
        titleRow,
        ChoiceRow(JsonPath('resolution'), Words('Resolution')),
        MaskRow(JsonPath('mask'), Words('Mask')),
      ],
    ),
    GroupSpec(
      id: 'behavior',
      label: Words('Behavior'),
      open: true,
      rows: <RowSpec>[
        SwitchRow(
          JsonPath('closeOnTeleport'),
          Words('Close on teleport'),
          fallback: true,
        ),
      ],
    ),
    selectionGroup,
    GroupSpec(
      id: 'refresh',
      label: Words('Refresh'),
      advanced: true,
      rows: <RowSpec>[
        ChoiceRow(
          JsonPath('refresh.mode'),
          Words('Mode'),
          options: <Choice>[
            ('dynamic', Words('Changing content')),
            ('always', Words('All content')),
          ],
        ),
        TimeRow(JsonPath('refresh.titleTicks'), Words('Title'), rule: _ticks),
        TimeRow(JsonPath('refresh.slotsTicks'), Words('Slots'), rule: _ticks),
        TimeRow(
          JsonPath('refresh.conditionsTicks'),
          Words('Conditions'),
          rule: _ticks,
        ),
        TimeRow(JsonPath('refresh.listTicks'), Words('List'), rule: _ticks),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  /// 0 leaves it to opening the window and to what an action asks for.
  static const NumberRule _ticks = NumberRule(min: 0, max: 1200, whole: true);

  @override
  List<PartGroup> get parts => <PartGroup>[
    inventoryKeys,
    inventorySlots,
    inventoryList,
    inventoryLooks,
    inventoryActions,
  ];

  @override
  Widget stage(PropertyContext context) => ChestStage(context);

  @override
  Widget play(PropertyContext context) => ChestPlay(context);
}
