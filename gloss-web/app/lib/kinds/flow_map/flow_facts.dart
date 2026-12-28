import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../commands/key_handler.dart';
import '../../frame/kit_words.dart';
import '../../library/row_parts.dart' show RowText;
import '../../logic/workspace_flow_graph.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import 'flow_board.dart';
import 'flow_parts.dart';

/// What the map says about its menus and routes. A fact opens to the ones that
/// it counts, and a press on one of those shows it on the map.
final class FlowFactsRow extends RowSpec {
  const FlowFactsRow() : super(JsonPath.document, const Words('Routes'));

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Object? watch(PropertyContext context) =>
      (FlowMap.of(context.workspace.store), context.session.ui.groupRevision);

  @override
  Widget build(PropertyContext context) => _Facts(
    FlowMap.of(context.workspace.store),
    context.session,
    context.session.ui.groupRevision,
  );
}

typedef _Counted = ({String id, String name, String? note, PartRef part});

enum _Fact {
  menus(Words('Menus in scope')),
  broken(Words('Dangling or ambiguous'), wrong: true),
  external(Words('External targets')),
  cycles(Words('Menus in cycles')),
  orphans(Words('Menus without inbound links')),
  unreadable(Words('Unreadable menus'), wrong: true);

  const _Fact(this.label, {this.wrong = false});

  final Words label;
  final bool wrong;

  List<_Counted> read(FlowBoard board) {
    List<_Counted> menus(bool Function(FlowNode node) counts) => <_Counted>[
      for (final FlowNode node in board.nodes)
        if (counts(node))
          (
            id: node.id,
            name: node.title,
            note: node.runtimeId,
            part: flowMenuRef(node.id),
          ),
    ];
    List<_Counted> routes(
      bool Function(WorkspaceFlowEdge edge) counts,
    ) => <_Counted>[
      for (final FlowNode node in board.nodes)
        for (final (int index, WorkspaceFlowEdge edge) in node.routes.indexed)
          if (counts(edge))
            (
              id: '${node.id}-$index',
              name: '${node.title}, ${edge.componentId}',
              note: routeText(edge),
              part: flowRouteRef(node, edge),
            ),
    ];
    bool Function(FlowNode) marked(FlowMark mark) =>
        (FlowNode node) => node.marks.contains(mark);

    return switch (this) {
      _Fact.menus => menus((FlowNode _) => true),
      _Fact.broken => routes(isBroken),
      _Fact.external => routes(
        (WorkspaceFlowEdge edge) =>
            edge.targetKind == WorkspaceFlowTargetKind.external,
      ),
      _Fact.cycles => menus(
        (FlowNode node) => board.graph.cycleDocumentIds.contains(node.id),
      ),
      _Fact.orphans => menus(marked(FlowMark.orphan)),
      _Fact.unreadable => menus(marked(FlowMark.unreadable)),
    };
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.board, this.session, this.revision);

  final FlowBoard board;
  final EditorSession session;

  /// Which of them are open lives in the session.
  final int revision;

  static String _key(_Fact fact) => 'flow-fact-${fact.name}';

  void _show(PartRef part) {
    session.ui.openPart(part);
  }

  @override
  Widget build(BuildContext context) => WorkList(
    label: const Words('Routes').text,
    words: KitWords.list,
    onKey: (KeyPress press, String _) => KeyCommands(session).letter(press),
    children: <Widget>[
      for (final _Fact fact in _Fact.values) ..._rows(fact, fact.read(board)),
    ],
  );

  List<Widget> _rows(_Fact fact, List<_Counted> counted) {
    final String key = _key(fact);
    final bool open =
        counted.isNotEmpty && (session.ui.groupOpen(key) ?? false);
    void toggle() => session.ui.setGroup(key, !open);
    return <Widget>[
      WorkRow(
        id: key,
        name: fact.label.text,
        expanded: counted.isEmpty ? null : open,
        onTap: counted.isEmpty ? null : toggle,
        marks: <Widget>[
          WorkCount(
            counted.length,
            tone: fact.wrong && counted.isNotEmpty
                ? WorkTone.problem
                : WorkTone.neutral,
          ),
        ],
      ),
      if (open)
        for (final _Counted one in counted)
          WorkRow(
            id: '$key-${one.id}',
            depth: 1,
            name: one.name,
            content: RowText(one.name, note: one.note, code: true),
            onTap: () => _show(one.part),
          ),
    ];
  }
}
