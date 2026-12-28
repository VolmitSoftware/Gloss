import 'package:arcane_ui/arcane_ui.dart';

import '../../doctype/doctype.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/leaderboard_ranking.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_hologram.dart';
import '../../model/gloss_leaderboard.dart';
import '../../model/gloss_scoreboard.dart';
import '../../model/json_codec.dart';
import '../../property/property_context.dart';
import '../../server/server_parts.dart' show dateText;
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/hologram.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/sidebar.dart';
import '../../state/editor_store.dart' show StoreNames;
import '../../state/workspace.dart';
import '../hologram/shown_hologram.dart';
import '../scoreboard/game_text.dart';
import '../scoreboard/sidebar.dart';
import 'sample_board.dart';

/// A ranking where players read it: in a hologram and in the sidebar. Those of
/// the workspace that name it show as they are.
class LeaderboardStage extends StatefulWidget {
  const LeaderboardStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<LeaderboardStage> createState() => _LeaderboardStageState();
}

class _LeaderboardStageState extends State<LeaderboardStage> {
  static const int _most = 10;

  PropertyContext get _part => widget.context;

  Map<String, double> _gained = const <String, double>{};
  SampleBoard? _board;

  @override
  Widget build(BuildContext context) => HudStage(
    part: _part,
    label: huiText('Leaderboard in game'),
    draw: _draw,
    crosshair: false,
    onPress: (HudPress press) {
      if (press.id case final String player) _rise(player);
    },
  );

  /// The player gets as much as it takes to stand above the next one.
  void _rise(String player) {
    final SampleBoard? board = _board;
    if (board == null) return;
    final int at = board.rows.indexWhere(
      (BoardRow row) => row.player == player,
    );
    if (at < 0) return;
    double more = board.step * 50;
    for (final BoardRow above in board.rows.take(at).toList().reversed) {
      final double lead = above.value - board.rows[at].value;
      if (lead > 0) {
        more = lead + board.step * 10;
        break;
      }
    }
    setState(
      () => _gained = <String, double>{
        ..._gained,
        player: (_gained[player] ?? 0) + more,
      },
    );
  }

  HudDrawing _draw(GameText seen) {
    final GlossDoc? doc = seen.store.glossDoc;
    if (doc is! GlossLeaderboardDoc) return HudDrawing.unreadable;
    final String id = seen.store.menuId;
    final SampleBoard board = _board = SampleBoard(
      id,
      doc,
      _part.session.sample,
      gained: _gained,
    );
    final int now = DateTime.now().millisecondsSinceEpoch;
    final GameText text = GameText(
      _part,
      seen.ms,
      values: board.variables(now),
    );
    final (String, List<HudLine>)? hologram = _hologram(id, text);
    final (String, HudSidebar)? sidebar = _sidebar(id, text, board);
    final List<HudLine> lines = hologram?.$2 ?? _lines(board, text);
    final HudSidebar beside = sidebar?.$2 ?? _rows(board, text);
    final HudState state = HudState(
      behind: <HudPart>[
        HudHologram(
          lines,
          distance: 4,
          up: -1,
          ids: _players(board, lines),
          beside: beside,
        ),
      ],
      hotbar: HudHotbar.of(_part.session.sample),
      sidebar: beside,
    );
    if (text.moves) seen.moves = true;
    final int next = leaderboardNextReset(doc.reset, now);
    return HudDrawing(
      (double _) => state,
      caption: <String?>[
        ?hologram?.$1,
        ?sidebar?.$1,
        if (doc.size > board.rows.length)
          huiText('{shown} of {total}', <String, Object?>{
            'shown': board.rows.length,
            'total': doc.size,
          }),
        if (next > 0)
          huiText('Resets {time}', <String, Object?>{
            'time': dateText(DateTime.fromMillisecondsSinceEpoch(next)),
          }),
      ],
    );
  }

  /// The rows that name a player of the ranking.
  static Map<int, Object> _players(SampleBoard board, List<HudLine> lines) {
    final Map<String, String> names = <String, String>{
      for (final BoardRow row in board.rows)
        if (plainGlossText(row.name) case final String name
            when name.isNotEmpty)
          name: row.player,
    };
    return <int, Object>{
      for (final (int at, HudLine line) in lines.indexed)
        for (final MapEntry<String, String> name in names.entries)
          if (line.plain.contains(name.key)) at: name.value,
    };
  }

  // --- the usual picture ------------------------------------------------------------

  static String _titleOf(String id) => <String>[
    for (final String word in id.split(RegExp('[-_/]')))
      if (word.isNotEmpty) '${word[0].toUpperCase()}${word.substring(1)}',
  ].join(' ');

  static HudLine _row(int rank, BoardRow row, GameText text) => HudLine.plain(
    '$rank. ',
    color: _colors[rank] ?? 0xAAAAAA,
  ).followedBy(HudLine.of(text.line(row.name)));

  static HudLine _value(BoardRow row, GameText text) =>
      HudLine.of(text.line(row.text, color: 0x55FFFF));

  static const Map<int, int> _colors = <int, int>{
    1: 0xFFAA00,
    2: 0xFFFFFF,
    3: 0xFF5555,
  };

  List<HudLine> _lines(SampleBoard board, GameText text) => <HudLine>[
    HudLine.plain(_titleOf(board.id), color: 0xFFFF55),
    for (final (int at, BoardRow row) in board.rows.take(_most).indexed)
      _row(
        at + 1,
        row,
        text,
      ).followedBy(HudLine.plain(' ')).followedBy(_value(row, text)),
  ];

  HudSidebar _rows(SampleBoard board, GameText text) {
    final List<BoardRow> rows = board.rows.take(_most).toList();
    return HudSidebar(
      HudLine.plain(_titleOf(board.id), color: 0xFFFF55),
      <HudScore>[
        for (final (int at, BoardRow row) in rows.indexed)
          (name: _row(at + 1, row, text), score: _value(row, text)),
      ],
      ids: <int, Object>{
        for (final (int at, BoardRow row) in rows.indexed) at: row.player,
      },
    );
  }

  // --- the documents that name it -----------------------------------------------------

  /// The first document of [type] that reads the ranking [id].
  (String, T)? _reader<T extends GlossDoc>(
    DocumentTypeAdapter type,
    String id,
    T Function(String json) read,
  ) {
    for (final WorkspaceDoc doc in _part.workspace.workspace.docs) {
      if (doc.kind != type.kind || !doc.json.contains('leaderboard.$id.')) {
        continue;
      }
      try {
        return (doc.runtimeId ?? doc.title, read(doc.json));
      } on FormatException {
        continue;
      } on HuiFormatException {
        continue;
      }
    }
    return null;
  }

  (String, List<HudLine>)? _hologram(String id, GameText text) {
    final (String, GlossHologramDoc)? found = _reader(
      DocumentTypes.hologram,
      id,
      decodeGlossHologramDoc,
    );
    if (found == null) return null;
    final ShownHologram shown = ShownHologram.of(found.$2, text);
    if (shown.isHidden) return null;
    return (
      found.$1,
      <HudLine>[
        for (final Object? line in huiReadList(shown.doc.toJson()['lines']))
          if (glossHologramLineText(line) case final String written
              when written.isNotEmpty)
            ...HudLine.of(text.line(written, rich: true)).split,
      ],
    );
  }

  (String, HudSidebar)? _sidebar(String id, GameText text, SampleBoard board) {
    final (String, GlossScoreboardDoc)? found = _reader(
      DocumentTypes.scoreboard,
      id,
      decodeGlossScoreboardDoc,
    );
    final HudSidebar? sidebar = found == null
        ? null
        : sidebarOf(found.$2, text);
    if (found == null || sidebar == null) return null;
    return (
      found.$1,
      HudSidebar(
        sidebar.title,
        sidebar.rows,
        ids: _players(board, <HudLine>[
          for (final HudScore row in sidebar.rows) row.name,
        ]),
      ),
    );
  }
}
