import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import 'panel_document.dart';
import 'panel_rows.dart';
import 'panel_setup.dart';

/// The panel that shows the menus of the map in the world. A map without one
/// has the way to make it here.
const PartGroup worldPanelGroup = PartGroup(
  id: 'world',
  label: Words('World panel'),
  list: panelRoot,
  fixed: true,
  ordered: false,
  advanced: true,
  entries: _entries,
  line: _line,
  page: _page,
  actions: <PartAction>[
    PartAction(
      Words('Export world panel'),
      _export,
      icon: ArcaneIcon.download,
      shownWhen: _isThere,
    ),
  ],
);

const PartRef worldPanelPart = PartRef('world', 'panel');

List<PartEntry> _entries(PropertyContext map) => const <PartEntry>[
  (key: 'panel', path: panelRoot),
];

bool _isThere(PropertyContext part) =>
    part.value(JsonPath.document) is Map<String, Object?>;

PartLine _line(PropertyContext part) => PartLine(
  _isThere(part)
      ? part.text(const JsonPath('id'), huiText('World panel'))
      : huiText('Not set up'),
  icon: ArcaneIcon.globe,
  muted: !_isThere(part),
);

void _export(PropertyContext part) => unawaited(
  part.session.saveFile(
    '${part.text(const JsonPath('id'), 'panel')}.json',
    utf8.encode(
      const JsonEncoder.withIndent('  ').convert(part.value(JsonPath.document)),
    ),
  ),
);

PageSpec _page(PropertyContext part) => _isThere(part) ? worldPanelPage : _new;

const PageSpec _new = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'world-new',
    label: Words('World panel'),
    open: true,
    rows: <RowSpec>[PanelSetupRow()],
  ),
]);

/// Every row writes through the guarded document of the panel.
const PageSpec worldPanelPage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'world',
    label: Words('World panel'),
    open: true,
    actions: <GroupAction>[
      GroupAction(Words('Export world panel'), ArcaneIcon.download, _export),
    ],
    rows: <RowSpec>[
      PanelRow(
        PickRow(
          JsonPath('rootMenuId'),
          Words('Root menu'),
          help: 'panel.rootMenuId',
          catalog: Catalog.menus,
        ),
      ),
      FactRow(Words('Panel id'), _id, help: 'panel.identity'),
      FactRow(Words('Panel UUID'), _uuid),
      FactRow(Words('Revision'), _revision, copies: false),
    ],
  ),
  GroupSpec(
    id: 'placement',
    label: Words('Placement'),
    open: true,
    rows: <RowSpec>[
      PanelRow(
        TextRow(
          JsonPath('transform.worldKey'),
          Words('World key'),
          help: 'panel.transform.world',
          code: true,
        ),
      ),
      PanelRow(
        TextRow(
          JsonPath('transform.worldUuid'),
          Words('World UUID'),
          help: 'panel.transform.world',
          code: true,
        ),
      ),
      PanelRow(PositionRow()),
      PanelRow(
        AxesRow(
          Words('Rotation'),
          <String>['yaw', 'pitch', 'roll'],
          help: 'panel.transform.rotation',
          rule: NumberRule(decimals: 2),
        ),
      ),
      PanelRow(
        NumberRow(
          JsonPath('transform.scale'),
          Words('Scale'),
          help: 'panel.transform.scale',
          rule: NumberRule(min: 0.05, max: 16, step: 0.05),
        ),
      ),
    ],
  ),
  GroupSpec(
    id: 'follow',
    label: Words('Follow'),
    open: true,
    rows: <RowSpec>[PanelRow(FollowRow())],
  ),
  GroupSpec(
    id: 'audience',
    label: Words('Audience and reach'),
    open: true,
    rows: <RowSpec>[
      PanelRow(AudienceRow()),
      PanelRow(
        TextRow(
          JsonPath('visibility.interactPermission'),
          Words('Interaction permission'),
          help: 'panel.visibility.interactPermission',
          code: true,
          placeholder: Words('myserver.gloss.panel'),
          shownWhen: _isSeen,
          onWrite: _writePermission,
        ),
      ),
      PanelRow(
        NumberRow(
          JsonPath('visibility.viewRange'),
          Words('View range'),
          help: 'panel.visibility.viewRange',
          rule: NumberRule(min: 0.05, max: 256),
          unit: Words('blocks'),
          onWrite: _writeViewRange,
        ),
      ),
      PanelRow(
        NumberRow(
          JsonPath('visibility.interactionRange'),
          Words('Interaction range'),
          help: 'panel.visibility.interactionRange',
          rule: NumberRule(min: 0.05, max: 32),
          unit: Words('blocks'),
        ),
      ),
      PanelRow(ConditionRow(JsonPath('show'), Words('Show condition'))),
    ],
  ),
]);

String _id(PropertyContext part) => part.text(const JsonPath('id'));
String _uuid(PropertyContext part) => part.text(const JsonPath('uuid'));
String _revision(PropertyContext part) =>
    '${part.value(const JsonPath('revision')) ?? ''}';

bool _isSeen(PropertyContext part) =>
    part.text(const JsonPath('visibility.mode')) != 'hidden';

String? _writePermission(PropertyContext part, Object? value) {
  final String text = '${value ?? ''}'.trim();
  return part.document.write(
    part.root.join(const JsonPath('visibility.interactPermission')),
    text.isEmpty ? null : text,
    step: 'change ${huiText('Interaction permission')}',
  );
}

/// Nobody can press what they do not see, so the shorter range comes along.
String? _writeViewRange(PropertyContext part, Object? value) {
  final num range = value! as num;
  const JsonPath reach = JsonPath('visibility.interactionRange');
  return part.document.writeAll(<JsonPath, Object?>{
    part.root.join(const JsonPath('visibility.viewRange')): range,
    if (part.number(reach) > range) part.root.join(reach): range,
  }, step: 'change ${huiText('View range')}');
}
