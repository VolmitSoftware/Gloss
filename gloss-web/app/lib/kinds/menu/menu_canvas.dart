import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../property/property_context.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../stage/brush.dart';
import '../../stage/slots.dart';
import '../../stage/stage_frame.dart';
import '../../stage/stage_palette.dart';
import '../../stage/stage_state.dart';
import '../../stage/world_stage_view.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../stage/stage_menu.dart';
import 'canvas_camera.dart';
import 'canvas_hand.dart';
import 'canvas_menus.dart';
import 'canvas_painter.dart';
import 'canvas_backdrop.dart' show paintBackdrop;
import 'canvas_run.dart';
import 'menu_board.dart';
import 'menu_looks.dart';

/// What the bar of the canvas shows.
typedef _Seen = ({
  int components,
  int selected,
  (String, bool)? toggle,
  (bool, bool, bool, bool, bool, bool) switches,
  (HuiBackdropMode, double, double) view,
  bool moves,
  bool hidden,
  bool advanced,
  bool locked,
  String? look,
});

/// The canvas on which the components of a menu are placed.
class MenuCanvas extends StatefulWidget {
  const MenuCanvas(this.context, {super.key});

  final PropertyContext context;

  @override
  State<MenuCanvas> createState() => _MenuCanvasState();
}

class _MenuCanvasState extends State<MenuCanvas> {
  static const String _box = 'menu-canvas';

  late final EditorSession _session = widget.context.session;
  late final EditorStore _store = widget.context.workspace.store;
  late final CanvasRun _run = CanvasRun(_session, widget.context.workspace);
  late final CanvasCamera _camera = CanvasCamera(
    _store,
    () => _run.scene.iconBounds,
    frames: _session.host.page.reducesMotion ? null : _frames,
  );
  late final CanvasHand _hand = CanvasHand(
    run: _run,
    document: widget.context.document,
    camera: _camera,
    reading: _session.reading,
    arrange: _session.commands.arrange!,
    onOpen: (String _) => _session.editPart(_session.ui.part),
  );
  late final MenuBoard _board = MenuBoard(widget.context, _run, _camera);
  late final Listenable _repaint = Together(<Listenable>[
    _run,
    _camera,
    _hand,
    _session,
  ]);
  StageMenuAt? _menu;
  DrawnPicture? _drawn;

  void Function() _frames(void Function(Duration at) onFrame) =>
      PageWindow.of(context).everyFrame(onFrame);

  @override
  void dispose() {
    _hand.dispose();
    _board.dispose();
    _camera.dispose();
    _run.dispose();
  }

  // --- the picture ----------------------------------------------------------------

  /// The sky at night is as dark as the dark backdrop.
  StagePalette get _palette => StagePalette.resolve(
    _store.backdrop == HuiBackdropMode.sky && _isNight
        ? HuiBackdropMode.dark
        : _store.backdrop,
    pageIsLight: !_session.isDark,
  );

  bool get _isNight {
    final double time = _session.sample.time % 24000;
    return time > 12800 && time < 23200;
  }

  void _paint(Brush page, double width, double height) {
    _camera.take(width, height);
    page
      ..palette = _palette
      ..viewport = _camera.viewport;
    const CanvasPainter().paint(page, scene: _run.scene, marks: _hand.marks);
  }

  late final DrawnPicture _behind = DrawnPicture(
    label: '',
    repaint: Together(<Listenable>[_store, _session]),
    paint: (Brush page, double _, double _) {
      page.palette = _palette;
      paintBackdrop(page, _store.backdrop);
    },
  );

  /// One for as long as its name holds, so that the page keeps the picture
  /// while only the bar changes.
  DrawnPicture get _picture {
    final String label = huiText('Menu canvas');
    if (_drawn case final DrawnPicture drawn when drawn.label == label) {
      return drawn;
    }
    final StageInput input = _hand.input;
    return _drawn = DrawnPicture(
      label: label,
      repaint: _repaint,
      paint: _paint,
      cursor: () => _hand.cursor,
      input: StageInput(
        onPress: input.onPress,
        onMove: input.onMove,
        onHover: input.onHover,
        onRelease: input.onRelease,
        onLeave: input.onLeave,
        onTravel: input.onTravel,
        onKey: input.onKey,
        onDown: input.onDown,
        onMenu: _askMenu,
      ),
    );
  }

  void _askMenu(StagePoint pressed) {
    final (:double x, :double y, :bool onComponent) = _hand.menuAt(pressed);
    final List<ArcaneMenuItem> items = onComponent
        ? componentMenu(_session, _store)
        : addHereMenu(
            _session,
            _store,
            _hand.offsetAt(_hand.worldAt(StagePoint(x, y))),
          );
    setState(() => _menu = StageMenu.of(context, _box, x, y, items));
  }

  /// The page of a browser names the Delete key for the box around the
  /// picture only.
  bool _key(KeyPress press) =>
      (press.key == BoxKey.delete || press.key == BoxKey.backspace) &&
      _hand.key(press);

  // --- the bar ----------------------------------------------------------------------

  _Seen _seen() {
    final HuiComponent? primary = _store.selected;
    return (
      components: _store.lookComponents.length,
      selected: _store.selectionIds.length,
      toggle: primary?.data is HuiToggleData
          ? (primary!.id, _store.togglePreviewFor(primary.id))
          : null,
      switches: (
        _store.snapToGrid,
        _store.showGrid,
        _store.showHitboxes,
        _store.showAnchors,
        _store.showNames,
        _store.trueRender,
      ),
      view: (_store.backdrop, _store.gridSize, _store.previewUiScale),
      moves: _run.moves,
      hidden: _run.scene.items.isEmpty,
      advanced: _session.advanced,
      locked: _session.open?.locked ?? true,
      look: _store.openLookId,
    );
  }

  StageState _state(_Seen seen) {
    if (seen.components == 0) {
      return StageEmpty(
        seen.look == null
            ? huiText('This menu is empty')
            : huiText('This look is empty'),
        actions: seen.locked
            ? const <Widget>[]
            : <Widget>[
                Button(
                  label: huiText('Add a button'),
                  size: ButtonSize.sm,
                  onPressed: () => _store.addComponent('button'),
                ),
                if (seen.look case final String look)
                  Button.outline(
                    label: huiText('Copy components from Default'),
                    size: ButtonSize.sm,
                    disabled: _store.menu.components.isEmpty,
                    onPressed: () => copyDefaultComponents(
                      _store,
                      _store.menu.variants.indexWhere(
                        (HuiMenuVariant each) => each.id == look,
                      ),
                    ),
                  )
                else
                  Button.outline(
                    label: huiText('Start from a template'),
                    size: ButtonSize.sm,
                    onPressed: () => _session.dialogs.newDocument(
                      kind: WorkspaceDocKind.menu,
                    ),
                  ),
              ],
      );
    }
    return seen.hidden
        ? StageEmpty(huiText('The show condition is false for this sample.'))
        : const StageReady();
  }

  @override
  Widget build(BuildContext context) => Watch<_Seen>(
    on: <Listenable>[_run, _session],
    pick: _seen,
    builder: (BuildContext context, _Seen seen) {
      _hand.locked = seen.locked;
      final (
        bool snap,
        bool grid,
        bool hitboxes,
        bool anchors,
        bool names,
        bool real,
      ) = seen.switches;
      return StageFrame(
        state: _state(seen),
        camera: _camera,
        world: _board.world,
        plays: seen.moves,
        note: _hand.note,
        onKey: _key,
        caption: seen.selected < 2
            ? null
            : huiText('{selected} of {total} selected', <String, Object?>{
                'selected': seen.selected,
                'total': seen.components,
              }),
        switches: <Widget>[
          if (seen.toggle case (final String id, final bool face))
            WorkChoice<bool>(
              label: huiText('Icon'),
              value: face,
              options: <WorkOption<bool>>[
                WorkOption<bool>(true, huiText('True icon')),
                WorkOption<bool>(false, huiText('False icon')),
              ],
              onChanged: (bool next) => _store.setTogglePreview(id, next),
            ),
        ],
        tools: <WorkTool>[
          WorkTool(
            huiText('Snap'),
            icon: ArcaneIcon.magnet,
            pressed: snap,
            onPressed: () => _store.snapToGrid = !_store.snapToGrid,
            priority: 2,
          ),
          WorkTool(
            huiText('Block grid'),
            icon: ArcaneIcon.grid3x3,
            pressed: grid,
            onPressed: () => _store.showGrid = !_store.showGrid,
            priority: 1,
          ),
        ],
        view: <ViewSwitch>[
          ViewSwitch(
            huiText('Hitboxes'),
            hitboxes,
            (bool on) => _store.showHitboxes = on,
          ),
          ViewSwitch(
            huiText('Anchors'),
            anchors,
            (bool on) => _store.showAnchors = on,
          ),
          ViewSwitch(
            huiText('Names'),
            names,
            (bool on) => _store.showNames = on,
          ),
          if (seen.advanced)
            ViewSwitch(
              huiText('Real positions'),
              real,
              (bool on) => _store.trueRender = on,
            ),
        ],
        viewItems: canvasViewItems(_session, _store),
        picture: _CanvasPicture(
          id: _box,
          behind: _behind,
          board: _board,
          picture: _picture,
          menu: _menu,
          onMenuClosed: () => setState(() => _menu = null),
        ),
      );
    },
  );
}

class _CanvasPicture extends StatelessWidget {
  const _CanvasPicture({
    required this.id,
    required this.behind,
    required this.board,
    required this.picture,
    required this.menu,
    required this.onMenuClosed,
  });

  final String id;
  final DrawnPicture behind;
  final MenuBoard board;
  final DrawnPicture picture;
  final StageMenuAt? menu;
  final VoidCallback onMenuClosed;

  static const BoxStyle _fills = BoxStyle(
    position: BoxPosition.relative,
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  static Widget _drawnOf(DrawnPicture picture) => WorkMemo(
    inputs: picture,
    builder: () => PlatformSlot<DrawnPicture>(
      pictureSlot,
      picture,
      fallback: const SizedBox.shrink(),
    ),
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    id: id,
    styles: const <BoxStyle>[_fills],
    children: <Widget>[
      _drawnOf(behind),
      WorldStageView(board.world, label: huiText('Menu'), stills: false),
      _drawnOf(picture),
      if (menu case final StageMenuAt open)
        StageMenu(open, label: picture.label, onClose: onMenuClosed),
    ],
  );
}
