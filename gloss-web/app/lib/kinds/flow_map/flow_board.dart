import 'dart:math' as math;

import '../../l10n/hui_localizations.dart';
import '../../l10n/words.dart';
import '../../library/library_list.dart' show folderPath;
import '../../logic/workspace_flow_graph.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';
import '../../state/workspace_panel.dart';
import 'flow_lines.dart';

/// Something about a menu that the map shows on it.
enum FlowMark {
  orphan(Words('Orphan')),
  unreadable(Words('Invalid JSON'), wrong: true),
  duplicate(Words('Duplicate id'), wrong: true);

  const FlowMark(this.label, {this.wrong = false});

  final Words label;
  final bool wrong;
}

/// A menu on the board. Its place and its size are in pixels at 100%.
final class FlowNode {
  const FlowNode({
    required this.id,
    required this.title,
    required this.runtimeId,
    required this.x,
    required this.y,
    required this.marks,
    required this.routes,
  });

  final String id, title, runtimeId;
  final double x, y;
  final List<FlowMark> marks;
  final List<WorkspaceFlowEdge> routes;

  static const double width = 228;
  static const int shownRoutes = 3;
  static const double headHeight = 46, marksHeight = 22, routeHeight = 18;

  /// Of the picture under the name, which is as wide as the box.
  static const double stillHeight = 72;

  int get lines => math.max(1, math.min(routes.length, shownRoutes + 1));

  double get height =>
      headHeight +
      stillHeight +
      (marks.isEmpty ? 0 : marksHeight) +
      lines * routeHeight +
      10;

  /// Where lines leave and reach it: beside its title.
  double get middle => y + headHeight / 2;

  bool holds(double atX, double atY) =>
      atX >= x && atX <= x + width && atY >= y && atY <= y + height;

  bool overlaps(double otherX, double otherY) =>
      (otherX - x).abs() < width + 16 && (otherY - y).abs() < 232;
}

/// The end of a route that leads to no menu.
final class FlowSink {
  const FlowSink(this.kind, this.x, this.y);

  final WorkspaceFlowTargetKind kind;
  final double x, y;

  static const double width = 122, height = 40;

  double get middle => y + height / 2;

  String get label => sinkLabel(kind);
}

typedef FlowBox = ({double left, double top, double right, double bottom});

/// The menus of a flow map with their places and the lines between them.
final class FlowBoard {
  FlowBoard._(this.panel, this.graph, this.nodes, this.sinks)
    : byId = <String, FlowNode>{
        for (final FlowNode node in nodes) node.id: node,
      };

  factory FlowBoard(WorkspacePanelData panel, WorkspaceFlowGraph graph) {
    final List<FlowNode> nodes = _place(panel, graph);
    return FlowBoard._(panel, graph, nodes, _sinksOf(graph, nodes));
  }

  final WorkspacePanelData panel;
  final WorkspaceFlowGraph graph;
  final List<FlowNode> nodes;
  final List<FlowSink> sinks;
  final Map<String, FlowNode> byId;

  late final List<FlowLine> lines = _linesOf(this);

  /// Routes that lead nowhere, and menus that no route can be read of.
  late final int wrong =
      graph.edges.where((WorkspaceFlowEdge edge) => isBroken(edge)).length +
      graph.invalidDocumentIds.length;

  /// What everything covers. Null for an empty board.
  late final FlowBox? bounds = _boundsOf(this);

  FlowNode? at(double x, double y) {
    // The one that is drawn last lies on top.
    for (final FlowNode node in nodes.reversed) {
      if (node.holds(x, y)) return node;
    }
    return null;
  }

  /// The line that runs nearest to a point, when that is [within] so many
  /// pixels of the board.
  FlowLine? lineAt(double x, double y, {required double within}) {
    FlowLine? nearest;
    double least = within;
    for (final FlowLine line in lines) {
      final double off = line.distanceTo(x, y);
      if (off > least) continue;
      least = off;
      nearest = line;
    }
    return nearest;
  }

  /// Every menu where it stands now, for a change of one of them: from then on
  /// none of them moves by itself.
  Map<String, WorkspacePanelPoint> places() => <String, WorkspacePanelPoint>{
    ...panel.positions,
    for (final FlowNode node in nodes)
      node.id: WorkspacePanelPoint(node.x, node.y),
  };

  /// The next menu on the side of [from] that an arrow key points to.
  FlowNode? beside(FlowNode from, {int dx = 0, int dy = 0}) {
    FlowNode? best;
    double least = double.infinity;
    for (final FlowNode node in nodes) {
      final double along = dx != 0
          ? (node.x - from.x) * dx
          : (node.y - from.y) * dy;
      if (identical(node, from) || along <= 1) continue;
      final double across = dx != 0
          ? (node.y - from.y).abs()
          : (node.x - from.x).abs();
      final double cost = along + across * 2;
      if (cost < least) {
        least = cost;
        best = node;
      }
    }
    return best;
  }

  static List<FlowNode> _place(
    WorkspacePanelData panel,
    WorkspaceFlowGraph graph,
  ) {
    final Map<String, WorkspacePanelPoint> arranged = arrangeWorkspaceFlowGraph(
      graph,
    );
    final Map<String, List<WorkspaceFlowEdge>> routes =
        <String, List<WorkspaceFlowEdge>>{};
    for (final WorkspaceFlowEdge edge in graph.edges) {
      routes
          .putIfAbsent(edge.sourceDocumentId, () => <WorkspaceFlowEdge>[])
          .add(edge);
    }
    FlowNode node(WorkspaceDoc doc, WorkspacePanelPoint at) => FlowNode(
      id: doc.id,
      title: doc.title,
      runtimeId: doc.runtimeId ?? '',
      x: at.x,
      y: at.y,
      marks: <FlowMark>[
        if (graph.invalidDocumentIds.contains(doc.id)) FlowMark.unreadable,
        if (graph.duplicateRuntimeIds.contains(doc.runtimeId))
          FlowMark.duplicate,
        if (graph.orphanDocumentIds.contains(doc.id)) FlowMark.orphan,
      ],
      routes: routes[doc.id] ?? const <WorkspaceFlowEdge>[],
    );

    final Map<String, FlowNode> placed = <String, FlowNode>{
      for (final WorkspaceDoc doc in graph.documents)
        if (panel.positions[doc.id] case final WorkspacePanelPoint at)
          doc.id: node(doc, at),
    };
    // A menu that is new on a board somebody laid out goes to the first free
    // place below the one it would have.
    final bool byHand = placed.isNotEmpty;
    for (final WorkspaceDoc doc in graph.documents) {
      if (placed.containsKey(doc.id)) continue;
      WorkspacePanelPoint at = arranged[doc.id]!;
      while (byHand &&
          placed.values.any((FlowNode other) => other.overlaps(at.x, at.y))) {
        at = WorkspacePanelPoint(at.x, at.y + flowRowPitch);
      }
      placed[doc.id] = node(doc, at);
    }
    return <FlowNode>[
      for (final WorkspaceDoc doc in graph.documents) placed[doc.id]!,
    ];
  }

  static List<FlowSink> _sinksOf(
    WorkspaceFlowGraph graph,
    List<FlowNode> nodes,
  ) {
    if (nodes.isEmpty) return const <FlowSink>[];
    final double x =
        nodes.map((FlowNode node) => node.x).reduce(math.max) + 340;
    final double y = nodes.map((FlowNode node) => node.y).reduce(math.min);
    final Set<WorkspaceFlowTargetKind> used = <WorkspaceFlowTargetKind>{
      for (final WorkspaceFlowEdge edge in graph.edges) edge.targetKind,
    };
    int row = 0;
    return <FlowSink>[
      for (final WorkspaceFlowTargetKind kind in _sinkKinds)
        if (used.contains(kind)) FlowSink(kind, x, y + row++ * 94),
    ];
  }

  static const List<WorkspaceFlowTargetKind> _sinkKinds =
      <WorkspaceFlowTargetKind>[
        WorkspaceFlowTargetKind.back,
        WorkspaceFlowTargetKind.home,
        WorkspaceFlowTargetKind.close,
      ];

  static List<FlowLine> _linesOf(FlowBoard board) {
    final Map<(String, Object), FlowLine> lines =
        <(String, Object), FlowLine>{};
    void add(FlowNode from, WorkspaceFlowEdge edge, Object end) => lines
        .putIfAbsent(
          (from.id, end),
          () => FlowLine(
            from,
            to: end is String ? board.byId[end] : null,
            sink: end is FlowSink ? end : null,
            routes: <WorkspaceFlowEdge>[],
          ),
        )
        .routes
        .add(edge);
    for (final FlowNode node in board.nodes) {
      for (final WorkspaceFlowEdge edge in node.routes) {
        if (edge.targetKind != WorkspaceFlowTargetKind.menu) {
          for (final FlowSink sink in board.sinks) {
            if (sink.kind == edge.targetKind) add(node, edge, sink);
          }
        } else if (edge.targetDocumentId != node.id) {
          add(node, edge, edge.targetDocumentId!);
        }
      }
    }
    return lines.values.toList();
  }

  static FlowBox? _boundsOf(FlowBoard board) {
    if (board.nodes.isEmpty) return null;
    double left = double.infinity, top = double.infinity;
    double right = double.negativeInfinity, bottom = double.negativeInfinity;
    void cover(double x, double y, double width, double height) {
      left = math.min(left, x);
      top = math.min(top, y);
      right = math.max(right, x + width);
      bottom = math.max(bottom, y + height);
    }

    for (final FlowNode node in board.nodes) {
      cover(node.x, node.y, FlowNode.width, node.height);
    }
    for (final FlowSink sink in board.sinks) {
      cover(sink.x, sink.y, FlowSink.width, FlowSink.height);
    }
    return (left: left, top: top, right: right, bottom: bottom);
  }
}

/// Reads the flow map that is open in a store. The menus are read again only
/// when one of them changed: a drag writes the map many times a second.
final class FlowMap {
  FlowMap._(this._store);

  static final Expando<FlowMap> _maps = Expando<FlowMap>();

  static FlowBoard of(EditorStore store) =>
      (_maps[store] ??= FlowMap._(store))._read();

  final EditorStore _store;
  List<Object?>? _menus;
  WorkspacePanelData? _panel;
  WorkspaceFlowGraph? _graph;
  FlowBoard? _board;

  FlowBoard _read() {
    final WorkspacePanelData panel =
        _store.panelDoc ?? const WorkspacePanelData();
    final Workspace workspace = _store.workspace;
    final List<Object?> menus = <Object?>[
      panel.scopeFolderId,
      for (final WorkspaceFolder folder in workspace.folders)
        (folder.id, folder.parentId),
      for (final WorkspaceDoc doc in workspace.docs)
        if (doc.kind == WorkspaceDocKind.menu)
          (doc.id, doc.title, doc.runtimeId, doc.folderId, doc.json),
    ];
    final bool same = _menus != null && _equal(_menus!, menus);
    if (!same) {
      _menus = menus;
      _graph = buildWorkspaceFlowGraph(workspace, panel);
    }
    if (same && identical(panel, _panel)) return _board!;
    _panel = panel;
    return _board = FlowBoard(panel, _graph!);
  }

  static bool _equal(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (int index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }
}

bool isBroken(WorkspaceFlowEdge edge) => switch (edge.targetKind) {
  WorkspaceFlowTargetKind.dangling ||
  WorkspaceFlowTargetKind.ambiguous ||
  WorkspaceFlowTargetKind.invalid => true,
  _ => false,
};

String sinkLabel(WorkspaceFlowTargetKind kind) => switch (kind) {
  WorkspaceFlowTargetKind.back => huiText('Back'),
  WorkspaceFlowTargetKind.home => huiText('Home'),
  WorkspaceFlowTargetKind.close => huiText('Close'),
  _ => kind.name,
};

/// Where a route goes, as one line: `push → shop`, `Back`, `warp-9 · dangling`.
/// The side of a toggle and the clicks stand before it when they matter.
String routeText(WorkspaceFlowEdge edge) {
  final String side = edge.branch == 'click' ? '' : '${edge.branch}: ';
  final String clicks = edge.triggers.length == 4
      ? ''
      : '${edge.triggers.join(' / ')}: ';
  final String before = '$side$clicks';
  return switch (edge.targetKind) {
    WorkspaceFlowTargetKind.menu => '$before${edge.mode} → ${edge.target}',
    WorkspaceFlowTargetKind.back ||
    WorkspaceFlowTargetKind.home ||
    WorkspaceFlowTargetKind.close => '$before${sinkLabel(edge.targetKind)}',
    WorkspaceFlowTargetKind.external => huiText(
      '{route} · outside scope',
      <String, Object?>{'route': '$before${edge.target}'},
    ),
    WorkspaceFlowTargetKind.dangling => huiText('{route} · dangling', <
      String,
      Object?
    >{
      'route':
          '$before${edge.target.isEmpty ? huiText('(missing target)') : edge.target}',
    }),
    WorkspaceFlowTargetKind.ambiguous => huiText(
      '{route} · duplicate runtime id',
      <String, Object?>{'route': '$before${edge.target}'},
    ),
    WorkspaceFlowTargetKind.invalid => huiText(
      '{route} · unknown mode',
      <String, Object?>{'route': '$before${edge.mode}'},
    ),
  };
}

/// The folders of the workspace by their path, `Shops / Food`, in its order.
List<({String id, String path})> flowFolders(Workspace workspace) =>
    <({String id, String path})>[
      for (final WorkspaceFolder folder in workspace.folders)
        (id: folder.id, path: folderPath(workspace, folder.id)),
    ]..sort(
      (({String id, String path}) a, ({String id, String path}) b) =>
          a.path.toLowerCase().compareTo(b.path.toLowerCase()),
    );
