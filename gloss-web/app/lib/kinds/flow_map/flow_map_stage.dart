import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../stage/brush.dart';
import '../../stage/slots.dart';
import '../../stage/stage_frame.dart';
import '../../stage/stage_state.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart';
import '../../state/workspace_panel.dart';
import '../../stage/stage_menu.dart';
import '../../stage/stage_palette.dart';
import 'flow_board.dart';
import 'flow_camera.dart';
import 'flow_hand.dart';
import 'flow_lines.dart';
import 'flow_painter.dart';
import 'flow_parts.dart';
import 'menu_stills.dart';

/// The menus of the workspace and how they lead to each other.
class FlowMapStage extends StatefulWidget {
  const FlowMapStage(
    this.context, {
    this.switches = const <Widget>[],
    super.key,
  });

  final PropertyContext context;
  final List<Widget> switches;

  @override
  State<FlowMapStage> createState() => _FlowMapStageState();
}

class _FlowMapStageState extends State<FlowMapStage> {
  static const String _box = 'flow-picture';
  late final EditorSession _session = widget.context.session;
  late final EditorStore _store = widget.context.workspace.store;
  late final FlowCamera _camera = FlowCamera(_store, () => _board.bounds);
  late final FlowHand _hand = FlowHand(
    store: _store,
    camera: _camera,
    selected: () => flowMenuOf(_session.ui.part),
    onSelect: _select,
    onOpen: _session.documents.open,
    onPlay: (FlowLine line) => playRoute(_session, line.routes.first),
  );
  late final MenuStills _stills = MenuStills.of(widget.context);
  late final FlowPainter _painter = FlowPainter(
    _stills,
    _session.host.pictures,
  );
  late final Listenable _repaint = Together(<Listenable>[
    _camera,
    _hand,
    _store,
    _store.workspace,
    _session,
    _session.ui,
    _stills,
    _session.host.pictures.ready,
  ]);
  PartRef? _shown;
  StageMenuAt? _menu;

  FlowBoard get _board => FlowMap.of(_store);

  @override
  void dispose() {
    _hand.dispose();
    _camera.dispose();
  }

  /// A menu that was opened in Contents or by a fact comes into sight.
  void _follow() {
    _hand.locked = widget.context.locked;
    final PartRef part = widget.context.part;
    if (part == _shown) return;
    _shown = part;
    final FlowNode? node = _board.byId[flowMenuOf(part)];
    if (node == null) return;
    PageWindow.of(context).afterBuild(() {
      if (mounted) _camera.show(node);
    });
  }

  void _draw() => _stills.want(widget.context, _board.graph.documents);

  void _select(String? id) {
    final PartRef part = id == null ? PartRef.document : flowMenuRef(id);
    // The page of the world panel stays where no menu was chosen.
    if (id == null && flowMenuOf(_session.ui.part) == null) return;
    // It is in sight already where it was pressed.
    _shown = part;
    _session.ui.openPart(part);
  }

  // --- the document -----------------------------------------------------------------

  void _write(WorkspacePanelData panel, String step) {
    _store.updatePanel(panel, coalesce: false, label: step);
    _camera.reset();
  }

  /// The places belong to the menus that were in sight, so another scope
  /// starts with none.
  void _scope(String? folder) {
    final WorkspacePanelData panel = _board.panel;
    if (folder == panel.scopeFolderId) return;
    _write(
      panel.copyWith(
        scopeFolderId: folder,
        clearScope: folder == null,
        positions: const <String, WorkspacePanelPoint>{},
      ),
      'change scope',
    );
  }

  void _arrange() => _write(
    _board.panel.copyWith(positions: const <String, WorkspacePanelPoint>{}),
    'arrange',
  );

  void _askMenu(StagePoint at) {
    final FlowNode? node = _hand.nodeAt(at);
    if (node != null) _select(node.id);
    final StageMenuAt? menu = StageMenu.of(
      context,
      _box,
      at.x,
      at.y,
      <ArcaneMenuItem>[
        if (node != null) ...<ArcaneMenuItem>[
          MenuItemAction(
            label: huiText('Open menu'),
            icon: ArcaneIcon.squarePen(size: IconSize.sm),
            onSelect: () => _session.documents.open(node.id),
          ),
          MenuItemAction(
            label: huiText('Properties'),
            icon: ArcaneIcon.slidersHorizontal(size: IconSize.sm),
            onSelect: () => _session.editPart(_session.ui.part),
          ),
        ] else ...<ArcaneMenuItem>[
          if (_canArrange)
            MenuItemAction(
              label: huiText('Arrange'),
              icon: ArcaneIcon.wand(size: IconSize.sm),
              onSelect: _arrange,
            ),
          MenuItemAction(
            label: huiText('Reset view'),
            icon: ArcaneIcon.scan(size: IconSize.sm),
            onSelect: _camera.reset,
          ),
        ],
      ],
    );
    setState(() => _menu = menu);
  }

  bool get _canArrange =>
      !widget.context.locked && _board.panel.positions.isNotEmpty;

  // --- the picture ------------------------------------------------------------------

  void _paint(Brush brush, double width, double height) {
    _camera.take(width, height);
    brush.palette = StagePalette.ofPage(isLight: !_session.isDark);
    _painter.paint(
      brush,
      _board,
      _camera,
      selected: flowMenuOf(_session.ui.part),
      hovered: _hand.hovered,
      pointed: _hand.pointed,
    );
  }

  static String _caption(FlowBoard board, String? warning) {
    if (warning != null) return warning;
    final String count = <String>[
      huiPlural(
        'flow.menus',
        board.nodes.length,
        oneEnglish: '{count} menu',
        otherEnglish: '{count} menus',
      ),
      huiPlural(
        'flow.routes',
        board.graph.edges.length,
        oneEnglish: '{count} route',
        otherEnglish: '{count} routes',
      ),
      if (board.wrong > 0)
        huiPlural(
          'flow.attention',
          board.wrong,
          oneEnglish: '{count} needs attention',
          otherEnglish: '{count} need attention',
        ),
    ].join(', ');
    return board.graph.scopeMissing
        ? huiText('This folder no longer exists. All menus are shown.')
        : count;
  }

  StageState _stateOf(FlowBoard board) => board.nodes.isNotEmpty
      ? const StageReady()
      : board.panel.scopeFolderId != null
      ? StageEmpty(
          huiText('No menus in this folder'),
          actions: <Widget>[
            if (!widget.context.locked)
              Button.outline(
                label: huiText('Show all folders'),
                size: ButtonSize.sm,
                onPressed: () => _scope(null),
              ),
          ],
        )
      : StageEmpty(huiText('No menus in this workspace'));

  Widget _scopeMenu(FlowBoard board) {
    final Workspace workspace = _store.workspace;
    final String? scope = board.graph.scopeMissing
        ? null
        : board.panel.scopeFolderId;
    final List<({String id, String path})> folders = flowFolders(workspace);
    final String shown =
        <String>[
          for (final ({String id, String path}) folder in folders)
            if (folder.id == scope) folder.path,
        ].firstOrNull ??
        huiText('All folders');
    MenuItemRadio item(String? id, String path) => MenuItemRadio(
      group: 'flow-scope',
      value: id ?? '',
      label: path,
      selected: id == scope,
      onChanged: (String _) => _scope(id),
    );
    return ArcaneDropdownMenu(
      trigger: Button.ghost(
        label: shown,
        semanticLabel: '${huiText('Scope')}, $shown',
        icon: ArcaneIcon.chevronDown(size: IconSize.sm),
        iconPosition: ButtonIconPosition.trailing,
        size: ButtonSize.sm,
        truncate: true,
        disabled: widget.context.locked,
      ),
      items: <ArcaneMenuItem>[
        MenuItemLabel(label: huiText('Scope')),
        item(null, huiText('All folders')),
        for (final ({String id, String path}) folder in folders)
          item(folder.id, folder.path),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    _follow();
    _draw();
    return Watch<(String, bool, String?, bool, String)>(
      on: <Listenable>[_store, _store.workspace],
      pick: () => (
        _caption(_board, _store.activePanel?.warning),
        _board.nodes.isEmpty,
        _board.panel.scopeFolderId,
        _canArrange,
        <String>[
          for (final ({String id, String path}) folder in flowFolders(
            _store.workspace,
          ))
            '${folder.id} ${folder.path}',
        ].join('\n'),
      ),
      builder: (BuildContext _, (String, bool, String?, bool, String) seen) {
        final FlowBoard board = _board;
        return StageFrame(
          sample: false,
          switches: <Widget>[
            ...widget.switches,
            // Without a folder there is nothing to choose, unless the map
            // still names one that is gone.
            if (seen.$5.isNotEmpty || seen.$3 != null) _scopeMenu(board),
          ],
          caption: seen.$1,
          state: _stateOf(board),
          camera: _camera,
          tools: <WorkTool>[
            WorkTool(
              huiText('Arrange'),
              icon: ArcaneIcon.wand,
              onPressed: seen.$4 ? _arrange : null,
              priority: 3,
            ),
          ],
          picture: _Picture(
            id: _box,
            menu: _menu,
            onMenuClosed: () => setState(() => _menu = null),
            picture: DrawnPicture(
              label: huiText('Flow map'),
              repaint: _repaint,
              paint: _paint,
              cursor: () => _hand.cursor,
              input: _hand.input(_askMenu),
            ),
          ),
        );
      },
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({
    required this.id,
    required this.picture,
    required this.menu,
    required this.onMenuClosed,
  });

  final String id;
  final DrawnPicture picture;
  final StageMenuAt? menu;
  final VoidCallback onMenuClosed;

  static const BoxStyle _room = BoxStyle(
    position: BoxPosition.relative,
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    id: id,
    styles: const <BoxStyle>[_room],
    children: <Widget>[
      PlatformSlot<DrawnPicture>(
        pictureSlot,
        picture,
        fallback: const SizedBox.shrink(),
      ),
      if (menu case final StageMenuAt open)
        StageMenu(open, label: picture.label, onClose: onMenuClosed),
    ],
  );
}
