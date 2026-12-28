import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';

import '../../logic/workspace_flow_graph.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import '../menu/menu_spec.dart';
import 'flow_board.dart';
import 'flow_lines.dart';

/// The menus of the map and, under each, where its components lead.
const PartGroup flowMenus = PartGroup(
  id: 'menus',
  label: Words('Menus'),
  list: _positions,
  fixed: true,
  ordered: false,
  entries: _menusOf,
  line: _menuLine,
  page: _menuPage,
  jsonOf: _menuJson,
  actions: <PartAction>[
    PartAction(Words('Open menu'), _open, icon: ArcaneIcon.squarePen),
  ],
  below: <PartGroup>[flowRoutes],
);

const PartGroup flowRoutes = PartGroup(
  id: 'routes',
  label: Words('Routes'),
  list: JsonPath.document,
  fixed: true,
  ordered: false,
  entries: _routesOf,
  line: _routeLine,
  page: _routePage,
  jsonOf: _routeJson,
  actions: <PartAction>[
    PartAction(Words('Play'), _play, icon: ArcaneIcon.play),
    PartAction(
      Words('Open component'),
      openComponent,
      icon: ArcaneIcon.squarePen,
    ),
  ],
);

const JsonPath _positions = JsonPath('positions');

PartRef flowMenuRef(String id) => PartRef(flowMenus.id, id);

/// The part of a route, by its place among the ones of its menu.
PartRef flowRouteRef(FlowNode node, WorkspaceFlowEdge edge) => PartRef(
  flowRoutes.id,
  '${node.routes.indexOf(edge)}',
  within: flowMenuRef(node.id),
);

/// The menu that a part of the map belongs to, or null.
String? flowMenuOf(PartRef part) => part.group == flowMenus.id
    ? part.key
    : part.group == flowRoutes.id
    ? part.within?.key
    : null;

FlowNode? _node(PropertyContext part) =>
    FlowMap.of(part.workspace.store).byId[flowMenuOf(part.part)];

WorkspaceFlowEdge? _edge(PropertyContext part) {
  final FlowNode? node = _node(part);
  final int? index = int.tryParse(part.part.key);
  return node == null || index == null || index >= node.routes.length
      ? null
      : node.routes[index];
}

// --- menus ------------------------------------------------------------------------

List<PartEntry> _menusOf(PropertyContext map) => <PartEntry>[
  for (final FlowNode node in FlowMap.of(map.workspace.store).nodes)
    (key: node.id, path: _positions.key(node.id)),
];

PartLine _menuLine(PropertyContext part) {
  final FlowNode? node = _node(part);
  if (node == null) return const PartLine('');
  return PartLine(
    node.title,
    note: node.marks.isEmpty
        ? null
        : node.marks.map((FlowMark mark) => mark.label.text).join(', '),
    icon: node.marks.any((FlowMark mark) => mark.wrong)
        ? ArcaneIcon.triangleAlert
        : ArcaneIcon.layoutDashboard,
  );
}

Object? _menuJson(PropertyContext part) {
  final String? json = part.workspace.workspace.byId(part.part.key)?.json;
  try {
    return json == null ? null : jsonDecode(json);
  } on FormatException {
    return json;
  }
}

void _open(PropertyContext part) =>
    part.session.documents.open(flowMenuOf(part.part)!);

PageSpec _menuPage(PropertyContext part) => const PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'menu',
    label: Words('Menu'),
    open: true,
    rows: <RowSpec>[
      FactRow(Words('Runtime id'), _runtimeId),
      FactRow(
        Words('State'),
        _state,
        copies: false,
        code: false,
        shownWhen: _hasMarks,
      ),
      _ButtonsRow(<PartAction>[PartAction(Words('Open menu'), _open)]),
    ],
  ),
]);

String _runtimeId(PropertyContext part) => _node(part)?.runtimeId ?? '';

bool _hasMarks(PropertyContext part) => _node(part)?.marks.isNotEmpty ?? false;

String _state(PropertyContext part) => <String>[
  for (final FlowMark mark in _node(part)?.marks ?? const <FlowMark>[])
    mark.label.text,
].join(', ');

// --- routes -----------------------------------------------------------------------

List<PartEntry> _routesOf(PropertyContext menu) => <PartEntry>[
  for (int index = 0; index < (_node(menu)?.routes.length ?? 0); index++)
    (key: '$index', path: JsonPath.document),
];

PartLine _routeLine(PropertyContext part) {
  final WorkspaceFlowEdge? edge = _edge(part);
  return edge == null
      ? const PartLine('')
      : PartLine(
          edge.componentId,
          note: routeText(edge),
          icon: isBroken(edge) ? ArcaneIcon.triangleAlert : ArcaneIcon.route,
        );
}

Object? _routeJson(PropertyContext part) {
  final WorkspaceFlowEdge edge = _edge(part)!;
  return <String, Object?>{
    'type': 'navigate',
    'mode': edge.mode,
    if (edge.target.isNotEmpty) 'target': edge.target,
  };
}

/// Opens the menu at the component that leads away from it.
void openComponent(PropertyContext part) {
  final WorkspaceFlowEdge edge = _edge(part)!;
  part.session.documents.open(edge.sourceDocumentId);
  part.session.editPart(PartRef(MenuSpec.components, edge.componentId));
}

void _play(PropertyContext part) => playRoute(part.session, _edge(part)!);

void _openTarget(PropertyContext part) =>
    part.session.documents.open(_edge(part)!.targetDocumentId!);

bool _hasTarget(PropertyContext part) => _edge(part)?.targetDocumentId != null;

PageSpec _routePage(PropertyContext part) => const PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'route',
    label: Words('Route'),
    open: true,
    rows: <RowSpec>[
      FactRow(Words('Component'), _component),
      FactRow(Words('Trigger'), _trigger, copies: false),
      FactRow(Words('Mode'), _mode, copies: false),
      FactRow(Words('Target'), _target, copies: false),
      _ButtonsRow(<PartAction>[
        PartAction(Words('Play'), _play),
        PartAction(Words('Open component'), openComponent),
        PartAction(Words('Open target'), _openTarget, shownWhen: _hasTarget),
      ]),
    ],
  ),
]);

String _component(PropertyContext part) => _edge(part)?.componentId ?? '';
String _mode(PropertyContext part) => _edge(part)?.mode ?? '';

String _trigger(PropertyContext part) {
  final WorkspaceFlowEdge? edge = _edge(part);
  if (edge == null) return '';
  return <String>[
    if (edge.branch != 'click') edge.branch,
    edge.triggers.length == 4 ? 'any' : edge.triggers.join(' / '),
  ].join(', ');
}

String _target(PropertyContext part) {
  final WorkspaceFlowEdge? edge = _edge(part);
  if (edge == null) return '';
  return switch (edge.targetKind) {
    WorkspaceFlowTargetKind.menu => edge.target,
    _ => routeText(edge),
  };
}

/// Buttons under the facts of a part.
final class _ButtonsRow extends RowSpec {
  const _ButtonsRow(this.actions) : super(JsonPath.document, const Words(''));

  final List<PartAction> actions;

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Object? watch(PropertyContext context) => <String>[
    for (final PartAction action in actions)
      if (action.shownWhen?.call(context) ?? true) action.label.english,
  ].join('|');

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(8),
    rowGap: Length.px(8),
    padding: Insets.symmetric(
      horizontal: Length.px(12),
      vertical: Length.px(8),
    ),
  );

  @override
  Widget build(PropertyContext context) => StyledBox(
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      for (final PartAction action in actions)
        if (action.shownWhen?.call(context) ?? true)
          Button.outline(
            label: action.label.text,
            size: ButtonSize.sm,
            onPressed: () => action.run(context),
          ),
    ],
  );
}
