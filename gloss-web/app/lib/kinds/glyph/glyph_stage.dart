import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/text/glyph_sheet.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_glyph.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../stage/hud/chat_room.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hologram.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../state/editor_store.dart';
import '../../session/document_view.dart';
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import 'glyph_table.dart';

/// The letters of the pack, and a text with them in the chat and in the world.
class GlyphStage extends StatefulWidget {
  const GlyphStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<GlyphStage> createState() => _GlyphStageState();
}

class _GlyphStageState extends State<GlyphStage> {
  /// Stands for the text with all glyphs as they are now.
  static const String _all = '';
  static const int _most = 12;

  PropertyContext get _part => widget.context;
  EditorStore get _store => _part.workspace.store;

  late final ChatRoom<String> _room = ChatRoom<String>(
    _part.session.playback,
    opening: const <String>[_all],
    onSend: (String text) => _room.say(text),
  );
  double _scroll = 0;
  bool _hasPack = true;
  GlyphTable _table = const GlyphTable(<GlyphCell>[]);

  @override
  void dispose() => _room.dispose();

  @override
  Widget build(BuildContext context) => HudStage(
    part: _part,
    label: huiText('Glyphs in game'),
    on: <Listenable>[_room],
    draw: _draw,
    crosshair: false,
    over: _room.field,
    onKey: _room.key,
    onPress: _press,
    onScroll: _travel,
    tools: <WorkTool>[
      WorkTool(
        huiText('Without pack'),
        icon: ArcaneIcon.packageX,
        pressed: !_hasPack,
        onPressed: () => setState(() => _hasPack = !_hasPack),
      ),
    ],
  );

  void _press(HudPress press) {
    switch (press.id) {
      case PartRef(group: 'glyphs', :final String key):
        final SheetGlyph? glyph = _store.workspaceGlyphs.glyphs[key];
        _room.insert(
          (glyph?.letters.length ?? 1) > 1
              ? "{{meter('$key', 1, 2)}}"
              : "{{glyph('$key')}}",
        );
      case PartRef(group: 'overlays', :final String key):
        _room.insert("{{overlay('$key')}}");
      case final PartRef style:
        _part.session.editPart(style);
      default:
        _room.press(press);
    }
  }

  void _travel(HudPress press, double way) {
    final double most = _table.scrollsOn(press.sheet);
    setState(() => _scroll = (_scroll + way).clamp(0, most));
  }

  HudDrawing _draw(GameText seen) {
    final GlossDoc? doc = _store.glossDoc;
    if (doc is! GlossGlyphDoc) return HudDrawing.unreadable;
    final GameText text = _hasPack
        ? seen
        : GameText(_part, seen.ms, hasPack: false);
    final GlyphSheet sheet = _store.workspaceGlyphs;
    _table = GlyphTable(
      <GlyphCell>[
        for (final GlossGlyph glyph in doc.glyphs)
          if (sheet.glyphs[glyph.id] case final SheetGlyph known)
            _cell(text, 'glyphs', known),
        for (final GlossGlyphOverlay overlay in doc.overlays)
          if (sheet.overlays[overlay.id] case final SheetGlyph known)
            _cell(text, 'overlays', known),
      ],
      scroll: _scroll,
      lines: _hasPack,
    );
    final String first = <String>[
      for (final GlossGlyph glyph in doc.glyphs.take(_most))
        "{{glyph('${glyph.id}')}}",
    ].join(' ');
    HudLine written(String what) =>
        HudLine.of(text.line(what == _all ? first : what, rich: true));
    seen.settles = _room.moves;
    if (text.moves) seen.moves = true;
    final HudState standing = HudState(
      behind: <HudPart>[
        _table,
        HudHologram(<HudLine>[
          if (_room.said.lastOrNull case final ChatSaid<String> last)
            ...written(last.what).split,
        ], up: -.45),
      ],
      hotbar: HudHotbar.of(_part.session.sample, dots: _dots(doc)),
    );
    return HudDrawing(
      (double _) => standing.copyWith(
        chat: HudChat(<HudChatLine>[
          for (final ChatSaid<String> line in _room.said)
            HudChatLine(written(line.what), age: _room.ageOf(line)),
        ], typed: _room.typed),
      ),
      caption: <String?>[
        if (doc.glyphs.isEmpty && doc.overlays.isEmpty) huiText('No glyphs'),
      ],
    );
  }

  GlyphCell _cell(GameText text, String group, SheetGlyph glyph) {
    final PartRef ref = PartRef(group, glyph.id);
    return GlyphCell(
      ref,
      glyph.id,
      HudLine.of(
        text.line(
          _hasPack
              ? glyph.tagged(Iterable<int>.generate(glyph.letters.length))
              : glyph.fallback,
          rich: true,
        ),
      ),
      height: glyph.height,
      ascent: glyph.ascent,
      open: _part.part == ref,
    );
  }

  /// The pictures of the open waypoint style on the bar where they show, from
  /// near to far.
  List<HudDot>? _dots(GlossGlyphDoc doc) {
    final PartRef part = _part.part;
    final GlossWaypointStyleAsset? style = part.group == 'waypoint-styles'
        ? doc.waypointStyles
              .where((GlossWaypointStyleAsset it) => it.id == part.key)
              .firstOrNull
        : doc.waypointStyles.firstOrNull;
    if (style == null || !_hasPack) return null;
    final int count = style.sprites.length;
    const double wide = 90;
    return <HudDot>[
      for (final (int at, GlossWaypointSprite sprite) in style.sprites.indexed)
        HudDot(
          count == 1 ? 0 : wide * (at / (count - 1) - .5),
          sprite: sprite.id,
          address: _part.workspace.images.byPath(sprite.image)?.dataUri,
          color: 0xFFFFFF,
          id: PartRef('waypoint-styles', style.id),
          label: '${style.id} ${sprite.id}',
        ),
    ];
  }
}
