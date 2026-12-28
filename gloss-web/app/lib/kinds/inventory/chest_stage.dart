import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_inventory.dart';
import '../../property/json_path.dart';
import '../../property/part_menu.dart';
import '../../property/part_tree.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/chest.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/item.dart';
import '../../stage/stage_menu.dart';
import '../../state/editor_store.dart'
    show StoreOpenDocument, EditorStoreWrites;
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import 'chest_drag.dart';
import 'chest_moves.dart';
import 'chest_view.dart';
import 'chest_window.dart';
import 'item_body.dart';

/// The chest as it opens for the sample. A press on a slot opens what fills it.
class ChestStage extends StatefulWidget {
  const ChestStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<ChestStage> createState() => _ChestStageState();
}

class _ChestStageState extends State<ChestStage> {
  static const JsonPath _variants = JsonPath('variants');

  PropertyContext get _part => widget.context;
  EditorSession get _session => _part.session;

  /// The last one that was drawn, for a press.
  ChestWindow? _window;

  /// The look of it, or -1 for Default.
  int _lookAt = -1;
  StageMenuAt? _menu;
  final ChestDrag _drag = ChestDrag();

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StyledBox(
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
      HudStage(
        part: _part,
        label: huiText('Chest window'),
        draw: _draw,
        on: <Listenable>[_drag],
        crosshair: false,
        onPress: _press,
        onGrab: _grab,
        onDrag: _move,
        onRelease: _release,
        onLost: _drag.drop,
        onKey: (KeyPress press) => press.key == BoxKey.escape && _drag.drop(),
      ),
      if (_menu case final StageMenuAt menu)
        StageMenu(
          menu,
          label: huiText('Chest window'),
          onClose: () => setState(() => _menu = null),
        ),
    ],
  );

  HudDrawing _draw(GameText text) {
    final GlossInventoryDoc? written = text.store.inventoryDoc;
    if (written == null) return HudDrawing.unreadable;
    final GlossInventoryDoc document = switch (_drag.rows) {
      final int rows => GlossInventoryDoc.fromJson(
        chestWithRows(written.toJson(), rows),
      ),
      null => written,
    };
    if (!text.shows(document.extras['show'])) return HudDrawing.notShown;
    final (DrawnLook look, int at) = _look(document, text);
    final ChestView view = ChestView(
      document,
      text,
      catalogs: _session.catalogs,
      look: at,
      lookPart: at < 0 ? null : PartRef('looks', look.id),
    );
    final ChestWindow window = _window = view.window;
    _lookAt = at;
    final List<HudItem?> items = sampleItems(_session.catalogs);
    final PartRef open = _part.part;
    final int marked = window.slots.indexWhere(
      (ChestSlot slot) => slot.part != null && slot.part == open,
    );
    final HudState state = HudState(
      hotbar: HudHotbar.of(_session.sample, items: items),
      window: view.hud(
        id: (ChestSlot slot) => HudChest.slotId(slot.index),
        marked: marked < 0 ? null : marked,
        marks: true,
        items: items,
        held: _drag.held,
        tips: !_drag.moves,
        resizes: !_part.locked,
        grips: open.isDocument || _drag.rows != null,
      ),
    );
    return HudDrawing(
      (double _) => state,
      caption: <String?>[look.caption(any: document.variants.isNotEmpty)],
    );
  }

  /// The open look, Default while something of the document itself is open,
  /// else the first one whose condition holds.
  (DrawnLook, int) _look(GlossInventoryDoc document, GameText text) {
    final String? open = DrawnLook.openIn(_part);
    if (open != null) {
      final int at = DrawnLook.indexOf(<String>[
        for (final Map<String, Object?> look in document.variants)
          '${look['id'] ?? ''}',
      ], open);
      if (at >= 0) return (DrawnLook(open, open: true), at);
    }
    final bool ofDocument = const <String>{
      'keys',
      'slots',
      'list',
    }.contains(_part.part.group);
    final int found = ofDocument ? -1 : ChestView.lookFor(document, text);
    if (found < 0) {
      return (DrawnLook(LookSpec.defaultKey, open: ofDocument), -1);
    }
    final PartRef? part = _session.parts?.partAt(_variants.at(found)).ref;
    return (DrawnLook(part?.key ?? '$found', open: false), found);
  }

  /// The look that is open, or that holds the open part.
  PartRef? get _openLook =>
      DrawnLook.openIn(_part) == null ? null : _lookPart(_part.part);

  /// An empty slot has nothing to open, so it offers what can fill it.
  void _press(HudPress press) {
    final ChestWindow? window = _window;
    if (press.second) _drag.drop();
    final int? index = HudChest.slotIn(press.id);
    if (window == null || index == null) return;
    final ChestSlot slot = window.slots[index];
    final String id = HudChest.slotId(index);
    if (press.second) return _askMenu(slot, id);
    if (slot.part case final PartRef part) return _session.editPart(part);
    final PartRef around = _openLook ?? PartRef.document;
    if (_part.part != around) _session.ui.openPart(around);
    _askMenu(slot, id);
  }

  bool _grab(HudPress press) => switch (_window) {
    final ChestWindow window when !_part.locked => _drag.take(
      press,
      window,
      _part.workspace.store.authoredJson,
      look: _lookAt >= 0,
    ),
    _ => false,
  };

  void _move(HudPress press) {
    final ChestWindow? window = _window;
    if (window != null) _drag.move(press, window, look: _lookAt >= 0);
  }

  void _release() {
    final ChestWindow? window = _window;
    final int? rows = _drag.rows;
    final (int, int)? exchange = _drag.exchange;
    _drag.drop();
    if (window == null) return;
    if (rows != null && rows != _part.workspace.store.inventoryDoc?.rows) {
      _change(
        (Map<String, Object?> document) => chestWithRows(document, rows),
        'change ${huiText('Rows')}',
      );
    }
    if (exchange case (final int from, final int to)) {
      final PartRef? part = window.slots[from].part;
      final bool changed = _change(
        (Map<String, Object?> document) => chestExchanged(
          document,
          from,
          to,
          columns: window.columns,
          holder: _lookAt < 0
              ? JsonPath.document
              : _variants.at(_lookAt).key('presentation'),
        ),
        'move slot',
      );
      if (!changed || part == null) return;
      _session.ui.openPart(
        part.group == 'slots'
            ? PartRef('slots', '$to', within: part.within)
            : part,
      );
    }
  }

  bool _change(
    Map<String, Object?> Function(Map<String, Object?> document) edit,
    String step,
  ) {
    final String? refused = _part.document.change(edit, step: step);
    if (refused != null) _session.messages.problem(refused);
    return refused == null;
  }

  void _askMenu(ChestSlot slot, String id) {
    final PartTree? parts = _session.parts;
    final BoxArea? area = PageWindow.of(context).areaOf(HudView.idOf(id));
    if (parts == null || area == null) return;
    final PartRef? ref = slot.part;
    final OpenPart? part = ref == null ? null : parts.find(ref);
    if (ref != null) _session.ui.openPart(ref);
    final bool ownSlot = ref?.group == 'slots';
    final PartRef? look = _openLook;
    final List<ArcaneMenuItem> items = <ArcaneMenuItem>[
      if (part != null) ...<ArcaneMenuItem>[
        MenuItemAction(
          label: huiText('Properties'),
          icon: ArcaneIcon.slidersHorizontal(size: IconSize.sm),
          onSelect: () => _session.editPart(part.ref),
        ),
        ...partMenu(parts, part),
      ],
      if (!_part.locked && !ownSlot) ...<ArcaneMenuItem>[
        if (part != null) const MenuItemSeparator(),
        if (part != null && slot.body.isNotEmpty)
          MenuItemAction(
            label: huiText('Own item for slot {slot}', <String, Object?>{
              'slot': slot.index,
            }),
            icon: ArcaneIcon.copyPlus(size: IconSize.sm),
            onSelect: () => _addSlot(slot.index, slot.body, look),
          )
        else
          for (final ItemBody body in ItemBody.values)
            MenuItemAction(
              label: huiText('Add {name} in slot {slot}', <String, Object?>{
                'name': body.title.text,
                'slot': slot.index,
              }),
              icon: body.icon(size: IconSize.sm),
              onSelect: () => _addSlot(slot.index, body.start, look),
            ),
      ],
    ];
    if (items.isEmpty) return;
    setState(
      () => _menu = (
        at: PointerSpot(area.left, area.bottom, at: Duration.zero),
        items: items,
      ),
    );
  }

  static PartRef? _lookPart(PartRef part) =>
      part.group == 'looks' || part.within == null
      ? part
      : _lookPart(part.within!);

  void _addSlot(int slot, Map<String, Object?> body, PartRef? look) {
    final PartTree? parts = _session.parts;
    final JsonPath holder = look == null
        ? const JsonPath('slots')
        : parts!
              .find(look)!
              .context
              .root
              .join(const JsonPath('presentation.slots'));
    final String? refused = _part.document.write(
      holder.key('$slot'),
      body,
      step: 'add part',
    );
    if (refused != null) {
      _session.messages.problem(refused);
      return;
    }
    _session.ui.openPart(PartRef('slots', '$slot', within: look));
  }
}
