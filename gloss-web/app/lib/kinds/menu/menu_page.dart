import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../config/defaults.dart';
import '../../l10n/hui_localizations.dart';
import '../../model/hui_menu.dart' show huiMaxDistanceCeiling;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart' show StoreNames;
import '../../value/value_rows.dart';
import 'menu_looks.dart';
import 'menu_rows.dart';

/// The steps of a place in the world, in blocks.
const NumberRule blockSteps = NumberRule(step: .05, decimals: 4);

const JsonPath _follow = JsonPath('followPlayer'),
    _lock = JsonPath('lockPosition');

String? _stillTurns(PropertyContext menu) =>
    menu.flag(_follow) && menu.flag(_lock)
    ? huiText('Position stays locked, but look changes can still turn it.')
    : null;

String _id(PropertyContext menu) => menu.workspace.store.menuId;

const GroupSpec _particles = GroupSpec(
  id: 'particles',
  label: Words('Particle layers'),
  count: JsonPath('particleLayers'),
  rows: <RowSpec>[
    ParticleRows(
      JsonPath('particleLayers'),
      Words('Particle layers'),
      never: <String>{'label', 'model'},
    ),
  ],
);

/// The settings of a menu. Its components, its looks and its named actions are
/// parts of their own.
const PageSpec menuPage = PageSpec(
  <GroupSpec>[
    GroupSpec(
      id: 'placement',
      label: Words('Placement'),
      open: true,
      rows: <RowSpec>[
        // Eye level and in reach, where every new menu opens.
        VectorRow(
          JsonPath('offset'),
          Words('Offset'),
          rule: blockSteps,
          standard: <num>[0, huiDefaultMenuHeight, huiDefaultMenuDistance],
        ),
        SwitchRow(_lock, Words('Lock position')),
        NotedSwitchRow(_follow, Words('Follow player'), _stillTurns),
        NumberRow(
          JsonPath('maxDistance'),
          Words('Max distance'),
          rule: NumberRule(min: 0, max: huiMaxDistanceCeiling, decimals: 2),
          unit: Words('blocks'),
          unlimited: true,
          unlimitedStart: 8,
        ),
      ],
    ),
    GroupSpec(
      id: 'closing',
      label: Words('Closing'),
      open: true,
      rows: <RowSpec>[
        SwitchRow(JsonPath('closeOnDeath'), Words('Close on death')),
        SwitchRow(JsonPath('closeOnTeleport'), Words('Close on teleport')),
      ],
    ),
    visibilityGroup,
    _particles,
    GroupSpec(
      id: 'variables',
      label: Words('Variables'),
      advanced: true,
      count: JsonPath('vars'),
      rows: <RowSpec>[
        MapRows(
          JsonPath('vars'),
          Words('Variables'),
          help: 'menu.vars',
          names: MapNames.variable,
          value: _variable,
        ),
      ],
    ),
    GroupSpec(
      id: 'server',
      label: Words('On the server'),
      rows: <RowSpec>[
        FactRow(Words('Menu file'), _file),
        FactRow(Words('Images'), _images),
        FactRow(Words('Test command'), _command),
        FactRow(Words('Permissions'), _permissions),
      ],
    ),
    inheritanceGroup,
  ],
  known: <JsonPath>[
    JsonPath('components'),
    JsonPath('variants'),
    JsonPath('actions'),
  ],
);

String _lastOf(JsonPath path) => '${path.last ?? ''}';

/// A menu starts its variables with calculations: a text stands in quotes.
RowSpec _variable(JsonPath path) =>
    ExpressionRow(path, Words(_lastOf(path)), result: ExpressionKind.text);

String _file(PropertyContext menu) => 'plugins/Gloss/menus/${_id(menu)}.json';
String _images(PropertyContext menu) => 'plugins/Gloss/images/';
String _command(PropertyContext menu) => '/gloss menu open ${_id(menu)}';
String _permissions(PropertyContext menu) =>
    'gloss.menus.open + gloss.open.${_id(menu)}';

/// Looks of a menu differ in their components and in the particles of the
/// menu.
const LookSpec menuLooks = LookSpec(
  values: JsonPath.document,
  defaults: JsonPath.document,
  copied: <JsonPath>[JsonPath('components')],
  page: PageSpec(
    <GroupSpec>[
      GroupSpec(
        id: 'components',
        label: Words('Components'),
        open: true,
        actions: <GroupAction>[
          GroupAction(
            Words('Copy components from Default'),
            ArcaneIcon.copy,
            _copyComponents,
            offWhen: _cannotCopy,
          ),
        ],
        shownWhen: _isLook,
        rows: <RowSpec>[
          FactRow(Words('Count'), _count, code: false, copies: false),
        ],
      ),
      _particles,
    ],
    known: <JsonPath>[JsonPath('components')],
  ),
);

bool _isLook(PropertyContext look) => look.part.key != LookSpec.defaultKey;

String _count(PropertyContext look) =>
    '${(look.value(const JsonPath('components')) as List<Object?>?)?.length ?? 0}';

void _copyComponents(PropertyContext look) =>
    copyDefaultComponents(look.workspace.store, look.root.last! as int);

String? _cannotCopy(PropertyContext look) =>
    look.workspace.store.menu.components.isEmpty
    ? huiText('Default has no components')
    : null;
