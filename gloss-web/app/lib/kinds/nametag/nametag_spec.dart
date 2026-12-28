import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/color_field.dart' show gameColors;
import '../nameplate/permission_looks.dart';
import 'nametag_stage.dart';

final class NametagSpec extends KindSpec {
  const NametagSpec();

  static const SampleSwitch sameTeam = SampleSwitch(
    'same-team',
    Words('Same team'),
  );

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.nametag;

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[sameTeam];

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
    permissionLooks(_looks, permission: 'gloss.nametag.rank'),
  ];

  static const ChoiceRow visibility = ChoiceRow(
    JsonPath('nameTagVisibility'),
    Words('Name visibility'),
    menu: true,
    options: <Choice>[
      ('always', Words('Always')),
      ('never', Words('Never')),
      ('hide_for_other_teams', Words('Hide for other teams')),
      ('hide_for_own_team', Words('Hide for own team')),
    ],
  );

  static const LookSpec _looks = LookSpec(
    page: PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'name',
        label: Words('Name'),
        open: true,
        rows: <RowSpec>[
          TextRow(JsonPath('prefix'), Words('Prefix'), preview: true),
          ChoiceRow(
            JsonPath('color'),
            Words('Name color'),
            menu: true,
            options: gameColors,
          ),
          TextRow(JsonPath('suffix'), Words('Suffix'), preview: true),
        ],
      ),
      GroupSpec(
        id: 'team',
        label: Words('Team'),
        open: true,
        rows: <RowSpec>[
          visibility,
          ChoiceRow(
            JsonPath('collision'),
            Words('Collision'),
            menu: true,
            options: <Choice>[
              ('always', Words('Always')),
              ('never', Words('Never')),
              ('push_other_teams', Words('Push other teams')),
              ('push_own_team', Words('Push own team')),
            ],
          ),
        ],
      ),
    ]),
  );

  @override
  Widget stage(PropertyContext context) => NametagStage(context);
}
