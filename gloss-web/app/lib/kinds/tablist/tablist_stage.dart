import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_tab_layout.dart';
import '../../model/gloss_tablist.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import 'tab.dart';
import 'tab_drag.dart';

/// The list behind the Tab key, over the game. Its cells and sections go where
/// the pointer brings them.
class TablistStage extends StatefulWidget {
  const TablistStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<TablistStage> createState() => _TablistStageState();
}

class _TablistStageState extends State<TablistStage> {
  PropertyContext get _part => widget.context;

  /// The names of 31 players are read again with every tick, but only while
  /// one of them moves.
  TabNames? _kept;
  final TabDrag _drag = TabDrag();

  /// The last one that was drawn, for a press.
  HudTab? _tab;
  TabNames? _names;
  int? _open;

  @override
  void initState() {
    super.initState();
    _drag.addListener(_forget);
  }

  @override
  void didUpdateWidget(TablistStage oldWidget) => _forget();

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _forget() => _kept = null;

  @override
  Widget build(BuildContext context) => HudStage(
    part: _part,
    label: huiText('Tab list in game'),
    crosshair: false,
    on: <Listenable>[_drag],
    draw: _draw,
    onPress: (HudPress press) {
      if (press.second) _drag.drop();
      if (press.id case final PartRef part) _part.session.editPart(part);
    },
    onGrab: _grab,
    onDrag: _drag.move,
    onLost: _drag.drop,
    onRelease: _release,
    onKey: (KeyPress press) => press.key == BoxKey.escape && _drag.drop(),
  );

  HudDrawing _draw(GameText text) {
    final GlossTablistDoc? written = text.store.tablistDoc;
    if (written == null) return HudDrawing.unreadable;
    if (!text.shows(written.extras['show'])) return HudDrawing.notShown;
    final TabPicture picture = TabPicture(
      _drag.values.isEmpty
          ? written
          : GlossTablistDoc.fromJson(_drag.over(written.toJson())),
      openIn: (String group) => DrawnLook.openIn(_part, group),
      partAt: _partAt,
    );
    final TabNames names = _namesOf(picture, text);
    if (names.moves) text.moves = true;
    final TabHeader around = picture.around(text);
    final GlossTabPresentation? grid = names.grid;
    final int? open = _open = grid == null
        ? null
        : _openIn(grid, names.holder!);
    final int? framed = _drag.at ?? open;
    final HudTab tab = _tab = HudTab(
      names.cells,
      header: around.header,
      footer: around.footer,
      open: framed == null ? null : tabPlaces(grid!)[framed],
      sizes: !_part.locked && framed != null && framed >= grid!.slots.length,
      resizes: !_part.locked && grid != null,
      grips:
          _part.part.group == 'layout' ||
          _drag.at == null && _drag.values.isNotEmpty,
    );
    final HudState state = HudState(
      hotbar: HudHotbar.of(_part.session.sample),
      tab: tab,
    );
    return HudDrawing(
      (double _) => state,
      caption: <String?>[
        _caption(
          huiText('Header and footer'),
          around.look,
          written.headerFooter.variants.isNotEmpty,
        ),
        _caption(
          huiText('List names'),
          names.names,
          written.listNames.variants.isNotEmpty,
        ),
        _caption(
          huiText('Layout'),
          names.layout,
          written.layout?.variants.isNotEmpty ?? false,
        ),
        if (names.skins) huiText('Skins not loaded'),
      ],
    );
  }

  TabNames _namesOf(TabPicture picture, GameText text) {
    final TabNames? still = _kept;
    if (still != null && !still.moves) return _names = still;
    return _names = _kept = picture.names(GameText(_part, text.ms));
  }

  TabPart? _partAt(JsonPath place) =>
      switch (_part.session.parts?.partAt(place).ref) {
        null => null,
        final PartRef part => (ref: part, open: part == _part.part),
      };

  /// Which of the fixed cells and sections is open in Properties.
  int? _openIn(GlossTabPresentation grid, JsonPath holder) {
    for (final (String list, int before, int count) in <(String, int, int)>[
      ('slots', 0, grid.slots.length),
      ('sections', grid.slots.length, grid.sections.length),
    ]) {
      for (int at = 0; at < count; at++) {
        if (_partAt(holder.key(list).at(at))?.open ?? false) return before + at;
      }
    }
    return null;
  }

  bool _grab(HudPress press) => switch ((_tab, _names?.grid, _names?.holder)) {
    (final HudTab tab, final GlossTabPresentation grid, final JsonPath holder)
        when !_part.locked =>
      _drag.take(press, tab, grid, holder, open: _open),
    _ => false,
  };

  void _release() {
    final int? at = _drag.at;
    final TabNames? names = _names;
    final bool moved = _drag.settle(_part, step: _drag.step);
    _drag.drop();
    if (!moved || at == null || names?.grid == null) return;
    final int cells = names!.grid!.slots.length;
    final TabPart? part = _partAt(
      at < cells
          ? names.holder!.key('slots').at(at)
          : names.holder!.key('sections').at(at - cells),
    );
    if (part != null) _part.session.ui.openPart(part.ref);
  }

  /// Names the look of one of the three. One without looks says nothing.
  static String? _caption(String name, DrawnLook? look, bool any) =>
      switch (look?.caption(any: any)) {
        null => null,
        final String caption => '$name: $caption',
      };
}
