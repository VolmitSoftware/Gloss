import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../model/gloss_nameplate.dart'
    show glossNameplateDefaultOffset, glossNameplateMaxLines;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../real_drops/entries_row.dart';
import 'health_bar_rows.dart';
import 'nameplate_stage.dart';
import 'permission_looks.dart';

final class NameplateSpec extends KindSpec {
  const NameplateSpec();

  static const SampleSwitch invisible = SampleSwitch(
    'invisible',
    Words('Invisible'),
  );
  static const SampleSwitch npc = SampleSwitch('npc', Words('NPC'));

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.nameplate;

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[invisible, npc];

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    for (final PartGroup looks in _groups) partsOnPage(looks),
    assignmentGroup,
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  LookSpec get looks => _looks;

  @override
  List<PartGroup> get groups => _groups;
  static final List<PartGroup> _groups = <PartGroup>[
    permissionLooks(_looks, permission: 'gloss.nameplate.rank'),
  ];

  static const SwitchRow hideSneaking = SwitchRow(
    JsonPath('hideSneaking'),
    Words('Hide while sneaking'),
    fallback: true,
  );
  static const SwitchRow hideInvisible = SwitchRow(
    JsonPath('hideInvisible'),
    Words('Hide invisible players'),
    fallback: true,
  );
  static const SwitchRow hideSpectator = SwitchRow(
    JsonPath('hideSpectator'),
    Words('Hide spectators'),
    fallback: true,
  );
  static const SwitchRow includeNpcs = SwitchRow(
    JsonPath('includeNpcs'),
    Words('Include NPCs'),
    fallback: true,
  );
  static const SwitchRow showSelf = SwitchRow(
    JsonPath('showSelf'),
    Words('Show own plate'),
  );

  static final LookSpec _looks = LookSpec(
    page: PageSpec(<GroupSpec>[
      const GroupSpec(
        id: 'lines',
        label: Words('Lines'),
        open: true,
        count: JsonPath('lines'),
        rows: <RowSpec>[
          LinesRow(
            JsonPath('lines'),
            Words('Lines'),
            textKey: 'text',
            limit: glossNameplateMaxLines,
            lineRows: <RowSpec>[
              ConditionRow(
                JsonPath('show'),
                Words('Show condition'),
                advanced: true,
              ),
            ],
          ),
        ],
      ),
      const GroupSpec(
        id: 'plate',
        label: Words('Health and placement'),
        open: true,
        rows: <RowSpec>[
          NumberRow(
            JsonPath('offset'),
            Words('Offset'),
            rule: NumberRule(min: -2, max: 8, step: .1),
            unit: Words('blocks'),
            fallback: glossNameplateDefaultOffset,
          ),
          NumberRow(
            JsonPath('healthSegments'),
            Words('Health segments'),
            rule: NumberRule(min: 1, max: 40, whole: true),
            fallback: 10,
          ),
          healthBarRow,
        ],
      ),
      const GroupSpec(
        id: 'players',
        label: Words('Players'),
        rows: <RowSpec>[
          hideSneaking,
          hideInvisible,
          hideSpectator,
          includeNpcs,
          showSelf,
        ],
      ),
      GroupSpec(
        id: 'relations',
        label: const Words('Relations'),
        count: const JsonPath('relations'),
        rows: <RowSpec>[
          EntriesRow(
            const JsonPath('relations'),
            const Words('Relations'),
            entry: 'relation',
            empty: const Words('None'),
            rows: (PropertyContext _) => const <RowSpec>[
              ConditionRow(JsonPath('when'), Words('When')),
              TextRow(JsonPath('color'), Words('Color code'), code: true),
            ],
            line: _relation,
            add: <EntryAdd>[
              EntryAdd(
                const Words('Relation'),
                (PropertyContext _, int _) => const <String, Object?>{
                  'when': "hasPermission('viewer', 'server.staff')",
                  'color': '&c',
                },
              ),
            ],
          ),
        ],
      ),
      for (final GroupSpec group in displayGroups.take(2)) _advanced(group),
    ]),
  );

  static EntryLine _relation(PropertyContext relation) => EntryLine(
    relation.text(const JsonPath('color'), '-'),
    note: '${relation.value(const JsonPath('when')) ?? 'true'}',
  );

  static GroupSpec _advanced(GroupSpec group) => GroupSpec(
    id: group.id,
    label: group.label,
    rows: group.rows,
    advanced: true,
  );

  @override
  Widget stage(PropertyContext context) => NameplateStage(context);
}
