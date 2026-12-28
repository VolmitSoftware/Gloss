import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../config/defaults.dart';
import '../../l10n/hui_localizations.dart';
import '../../model/preview_doc.dart';
import '../../property/json_path.dart';
import '../../property/part_menu.dart';
import '../../property/part_tree.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../stage/brush.dart';
import '../../stage/slots.dart';
import '../../stage/stage_frame.dart';
import '../../stage/stage_state.dart';
import '../../stage/world_pack.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'card_camera.dart';
import 'card_element.dart';
import 'card_hand.dart';
import 'card_painter.dart';
import 'card_parts.dart';
import 'card_target_row.dart' show CardPick;
import 'open_card.dart';
import 'card_target.dart';
import '../../stage/stage_menu.dart';
import '../../stage/stage_palette.dart';

/// The card in its own pixels, where its elements are chosen, moved and
/// resized.
class CardStage extends StatefulWidget {
  const CardStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<CardStage> createState() => _CardStageState();
}

class _CardStageState extends State<CardStage> {
  static const String _box = 'card-picture';

  late final EditorSession _session = widget.context.session;
  late final EditorStore _store = widget.context.workspace.store;
  late final OpenCard _run = OpenCard(_session, _store);
  late final CardPainter _painter = CardPainter(
    _session.host.pictures,
    _session.host.world,
  );
  late final CardCamera _camera = CardCamera(
    _store,
    () => cardBounds(_run.scene, _painter),
  );
  late final CardHand _hand = CardHand(
    store: _store,
    run: _run,
    camera: _camera,
    painter: _painter,
    pick: _pick,
    write: _writeFrame,
    selected: () => _element,
    onSelect: _select,
    onOpen: () => _session.editPart(_session.ui.part),
    onDelete: _delete,
  );
  late final CardPick _pick = CardPick.of(_session);
  late final Listenable _repaint = Together(<Listenable>[
    _run,
    _pick,
    _session.host.world,
    _camera,
    _hand,
    _session.host.pictures.ready,
    _session,
  ]);

  /// The place of the open element in the document.
  int? _element;
  PartRef? _shown;
  StageMenuAt? _menu;

  bool _slots = false;

  @override
  void initState() {
    final WorldPack pack = _session.host.world;
    if (pack.index == null) unawaited(pack.load());
  }

  @override
  void dispose() {
    _pick.stop();
    _hand.dispose();
    _run.dispose();
    _camera.dispose();
  }

  // --- parts --------------------------------------------------------------------

  static const JsonPath _elements = JsonPath('elements');

  void _follow() {
    final PartRef part = widget.context.part;
    if (part != _shown) {
      _shown = part;
      _hand.forget();
    }
    _hand.locked = widget.context.locked;
    final OpenPart? open = part.group == cardElements.id
        ? _session.parts?.find(part)
        : null;
    _element = switch (open?.context.root.last) {
      final int index => index,
      _ => null,
    };
  }

  void _select(int? element) {
    final PartRef part = element == null || element < 0
        ? PartRef.document
        : _session.parts!.partAt(_elements.at(element)).ref;
    // The settings of a target or of the whole card stay open where nothing
    // was chosen on the stage.
    if (part.isDocument && _element == null) return;
    // What the hand says about it stays in the caption.
    _shown = part;
    _element = element;
    _session.ui.openPart(part);
  }

  void _writeFrame(String key, int value) {
    final String? problem = widget.context.document.write(
      const JsonPath('card').key(key),
      value,
      step: 'change $key',
    );
    if (problem != null) _session.messages.problem(problem);
  }

  void _delete() {
    if (_open case final OpenPart part) _session.parts!.delete(part);
  }

  OpenPart? get _open =>
      _element == null ? null : _session.parts!.find(_session.ui.part);

  /// Adds an element, in the middle of the card or at a point of it.
  void _add(String type, {double x = 0, double y = 0}) {
    final HuiPreviewElement element = createDefaultPreviewElement(type)
      ..x = x.round()
      ..y = y.round();
    final int index = _store.previewDoc?.elements.length ?? 0;
    final String? problem = widget.context.document.insert(
      _elements,
      index,
      element.toJson(),
      step: 'add part',
    );
    if (problem != null) {
      _session.messages.problem(problem);
      return;
    }
    _select(index);
  }

  void _askMenu(StagePoint at) {
    if (widget.context.locked) return;
    final int? element = _hand.elementAt(at);
    final ({double x, double y}) card = _hand.cardPoint(at);
    if (element != null) _select(element);
    final PartTree parts = _session.parts!;
    final StageMenuAt? menu = StageMenu.of(
      context,
      _box,
      at.x,
      at.y,
      element != null
          ? <ArcaneMenuItem>[
              MenuItemAction(
                label: huiText('Properties'),
                icon: ArcaneIcon.slidersHorizontal(size: IconSize.sm),
                onSelect: () => _session.editPart(_session.ui.part),
              ),
              const MenuItemSeparator(),
              ...partMenu(parts, _open!),
            ]
          : <ArcaneMenuItem>[
              for (final CardElementType type in CardElementType.values)
                MenuItemAction(
                  label: type.addHere.text,
                  icon: type.icon(size: IconSize.sm),
                  onSelect: () => _add(type.name, x: card.x, y: card.y),
                ),
            ],
    );
    setState(() => _menu = menu);
  }

  /// The page of a browser has the Delete key for the box around the picture
  /// only.
  bool _key(KeyPress press) =>
      (press.key == BoxKey.delete || press.key == BoxKey.backspace) &&
      _hand.key(press);

  // --- the picture ----------------------------------------------------------------

  void _paint(Brush brush, double width, double height) {
    final double before = _camera.zoom;
    _camera.take(width, height);
    brush
      ..palette = StagePalette.ofPage(isLight: !_session.isDark)
      ..fillAll(brush.palette.background);
    _draw(brush);
    // A text is as wide as it was drawn, so the first view is fitted again
    // once the widths are known.
    if (_camera.fitted && !_measured) {
      _measured = _run.scene.items.isNotEmpty;
      _camera.fitAgain();
      if (_camera.zoom != before) {
        brush.fillAll(brush.palette.background);
        _draw(brush);
      }
    }
  }

  bool _measured = false;

  void _draw(Brush brush) => _painter.paint(
    brush,
    view: _camera.view,
    scene: _run.scene,
    textureFor: _store.catalogs.textureFor,
    tick: _run.sim.time.round(),
    marks: CardMarks(
      grid: _store.showGrid,
      selected: _element,
      hovered: _hand.hovered,
      grips: _hand.grips,
      edge: _hand.edge,
      slots: _slots,
    ),
  );

  String? get _caption {
    if (_hand.says case final String says) return says;
    final HuiPreviewElement? element = _store.previewSelectedElement;
    final String? failure = _run.failures.firstOrNull;
    if (failure != null) return failure;
    return element == null || _element == null ? null : cardSizeNote(element);
  }

  StageState get _state {
    if (_run.scene.items.isNotEmpty) return const StageReady();
    if (_store.previewDoc?.elements.isNotEmpty ?? false) {
      return StageEmpty(
        huiText('Nothing is drawn for {name}', <String, Object?>{
          'name': cardTargetName(_store),
        }),
      );
    }
    return StageEmpty(
      huiText('Nothing drawn yet'),
      actions: <Widget>[
        if (!widget.context.locked)
          ArcaneDropdownMenu(
            trigger: Button(
              label: huiText('Add'),
              icon: ArcaneIcon.plus(size: IconSize.sm),
              size: ButtonSize.sm,
            ),
            items: <ArcaneMenuItem>[
              for (final CardElementType type in CardElementType.values)
                MenuItemAction(
                  label: type.title.text,
                  icon: type.icon(size: IconSize.sm),
                  onSelect: () => _add(type.name),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    _follow();
    final StageInput input = _hand.input;
    return Watch<(String?, bool, bool, int, bool)>(
      on: <Listenable>[_run, _hand],
      pick: () => (
        _caption,
        _run.moves,
        _run.scene.items.isEmpty,
        _store.previewDoc?.elements.length ?? 0,
        _store.showGrid,
      ),
      builder: (BuildContext _, (String?, bool, bool, int, bool) seen) =>
          StageFrame(
            sample: false,
            switches: <Widget>[CardTarget(_store)],
            caption: seen.$1,
            state: _state,
            camera: _camera,
            plays: seen.$2,
            tools: <WorkTool>[
              WorkTool(
                huiText('Step one second'),
                icon: ArcaneIcon.stepForward,
                onPressed: _store.previewSim.step,
                priority: 3,
              ),
            ],
            view: <ViewSwitch>[
              ViewSwitch(
                huiText('Pixel grid'),
                seen.$5,
                (bool on) => _store.showGrid = on,
              ),
              ViewSwitch(
                huiText('Slots'),
                _slots,
                (bool on) => setState(() => _slots = on),
              ),
            ],
            onKey: _key,
            picture: _Picture(
              id: _box,
              menu: _menu,
              onMenuClosed: () => setState(() => _menu = null),
              picture: DrawnPicture(
                label: huiText('Card'),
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
              ),
            ),
          ),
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

  @override
  Widget build(BuildContext context) => StyledBox(
    id: id,
    styles: const <BoxStyle>[
      BoxStyle(
        position: BoxPosition.relative,
        display: BoxDisplay.flex,
        direction: FlexDirection.column,
        grow: 1,
        minWidth: Length.zero,
        minHeight: Length.zero,
      ),
    ],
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
