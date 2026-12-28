import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../entity_overlays/token_text_row.dart';
import 'tablist_layout.dart';
import 'tablist_stage.dart';

/// The list of players behind the Tab key. Its header, the names in it and
/// its grid are chosen apart from each other, so each has looks of its own.
final class TablistSpec extends KindSpec {
  const TablistSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.tablist;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'headerFooter',
      label: const Words('Header and footer'),
      open: true,
      rows: <RowSpec>[
        const SwitchRow(
          JsonPath('headerFooter.enabled'),
          Words('Enabled'),
          within: Words('Header and footer'),
        ),
        const ConditionRow(
          JsonPath('headerFooter.show'),
          Words('Show condition'),
          within: Words('Header and footer'),
          advanced: true,
        ),
        PartsRow(_headerFooter.group),
      ],
    ),
    GroupSpec(
      id: 'listNames',
      label: const Words('List names'),
      open: true,
      rows: <RowSpec>[
        const SwitchRow(
          JsonPath('listNames.enabled'),
          Words('Enabled'),
          within: Words('List names'),
        ),
        const ConditionRow(
          JsonPath('listNames.show'),
          Words('Show condition'),
          within: Words('List names'),
          advanced: true,
        ),
        PartsRow(_listNames.group),
      ],
    ),
    GroupSpec(
      id: 'layout',
      label: const Words('Layout'),
      open: true,
      rows: <RowSpec>[
        const SwitchRow(
          JsonPath('layout.enabled'),
          Words('Enabled'),
          within: Words('Layout'),
        ),
        const ConditionRow(
          JsonPath('layout.show'),
          Words('Show condition'),
          within: Words('Layout'),
          advanced: true,
        ),
        PartsRow(tablistLayouts.group),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    _headerFooter.group,
    _listNames.group,
    tablistLayouts.group,
  ];

  static const LookSpec _headerFooter = LookSpec(
    id: 'headerFooter',
    label: Words('Header and footer'),
    list: JsonPath('headerFooter.variants'),
    defaults: JsonPath('headerFooter.presentation'),
    sampleCondition: "viewer.world == 'world_nether'",
    page: PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'text',
        label: Words('Text'),
        open: true,
        rows: <RowSpec>[
          TextAreaRow(JsonPath('header'), Words('Header'), preview: true),
          TextAreaRow(JsonPath('footer'), Words('Footer'), preview: true),
        ],
      ),
    ]),
  );

  static const LookSpec _listNames = LookSpec(
    id: 'listNames',
    label: Words('List names'),
    list: JsonPath('listNames.variants'),
    defaults: JsonPath('listNames.presentation'),
    sampleCondition: "inGroup('subject', 'vip')",
    page: PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'text',
        label: Words('Text'),
        open: true,
        rows: <RowSpec>[
          TokenTextRow(
            JsonPath('format'),
            Words('Format'),
            tokens: tablistNameTokens,
          ),
        ],
      ),
    ]),
  );

  @override
  Widget stage(PropertyContext context) => TablistStage(context);
}
