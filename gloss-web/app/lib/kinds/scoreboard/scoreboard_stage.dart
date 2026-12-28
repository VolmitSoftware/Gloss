import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_show.dart';
import '../../logic/preview_expr.dart';
import '../../logic/scoreboard_layout.dart';
import '../../logic/scoreboard_selection.dart';
import '../../model/gloss_scoreboard.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import '../../stage/hud/draft.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/hud_world.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/name_tag.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../stage/hud/stage_run.dart';
import '../../stage/playback.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../tablist/tablist_players.dart';
import 'board_score.dart';
import 'game_text.dart';
import 'sidebar.dart';

/// The sidebar at the right edge of the game's screen. The pages of a board are
/// the time line, and an objective that is open holds its place open.
class ScoreboardStage extends StatefulWidget {
  const ScoreboardStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<ScoreboardStage> createState() => _ScoreboardStageState();
}

/// Where a page starts, what it is called, and its place in the list.
typedef _Turn = (int start, String name, int page);

class _ScoreboardStageState extends State<ScoreboardStage> {
  static const String _title = 'title';

  PropertyContext get _part => widget.context;
  Playback get _playback => _part.session.playback;
  late final StageRun _run = StageRun(_playback);

  /// The time of a page that somebody drags on the time line, and the look the
  /// pages belong to.
  final Draft _draft = Draft();
  JsonPath _holder = _presentation;
  static const JsonPath _presentation = JsonPath('presentation');

  late PageWindow _window;

  /// Where each page starts, what it is called and its place in the list, with
  /// the length of the round. Empty while the board stands on one page.
  List<_Turn> _turns = const <_Turn>[];
  int _round = 0;
  bool _asked = false;

  @override
  void dispose() {
    _run.end();
    _draft.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _window = PageWindow.of(context);
    return HudStage(
      part: _part,
      label: huiText('Scoreboard in game'),
      draw: _draw,
      on: <Listenable>[_draft],
      world: _part.part == const PartRef('objectives', 'belowName')
          ? HudWorld.somebody
          : null,
      onPress: (HudPress press) {
        if (press.id == _title) _turn();
      },
    );
  }

  /// Takes the pages that come up. It is asked with every tick.
  void _follow(List<_Turn> turns, int round) {
    final bool same =
        round == _round &&
        turns.length == _turns.length &&
        turns.indexed.every(((int, _Turn) it) => _turns[it.$1] == it.$2);
    if (_asked && same) return;
    final bool first = !_asked;
    _asked = true;
    _turns = turns;
    _round = round;
    // The clock tells the boxes that are just being built.
    _window.afterBuild(() {
      if (!mounted || _turns != turns) return;
      final double? length = turns.isEmpty ? null : round.toDouble();
      final List<PlayMark> marks = <PlayMark>[
        for (final (int at, (int start, String name, _)) in turns.indexed)
          _border(start, name, PlayTone.event, at == 0 ? null : turns[at - 1]),
        if (turns.isNotEmpty)
          _border(round, huiText('End'), PlayTone.wait, turns.last),
      ];
      if (first) {
        _run.begin(length: length, loops: length != null, marks: marks);
      } else {
        _run.refit(length: length, loops: length != null, marks: marks);
      }
    });
  }

  /// The end of the page [before], which can be dragged.
  PlayMark _border(int tick, String words, PlayTone tone, _Turn? before) {
    if (before == null || _part.locked) {
      return PlayMark(tick.toDouble(), words, tone);
    }
    final (int start, _, int page) = before;
    final JsonPath path = _holder
        .join(const JsonPath('layout.pages'))
        .at(page)
        .key('durationTicks');
    return PlayMark(
      tick.toDouble(),
      words,
      tone,
      onMove: (double to) {
        final int ticks = (to.round() - start).clamp(1, 72000);
        _draft.values = <JsonPath, Object?>{
          if (ticks != tick - start) path: ticks,
        };
      },
      onDone: (bool counts) => _draft.settle(
        _part,
        step: 'change ${huiText('Duration')}',
        counts: counts,
      ),
    );
  }

  /// The next page, whatever is left of this one.
  void _turn() {
    if (_turns.isEmpty) return;
    final double tick = _playback.tick;
    final bool plays = _playback.playing;
    _playback.seek(
      _turns
          .firstWhere(
            (_Turn turn) => turn.$1 > tick,
            orElse: () => _turns.first,
          )
          .$1
          .toDouble(),
    );
    if (plays) _playback.play();
  }

  HudDrawing _draw(GameText text) {
    final GlossScoreboardDoc? stored = text.store.scoreboardDoc;
    if (stored == null) return _still(HudDrawing.unreadable);
    final GlossScoreboardDoc document = _draft.values.isEmpty
        ? stored
        : GlossScoreboardDoc.fromJson(_draft.over(stored.toJson()));
    if (_part.part.group == 'objectives') {
      final Object? slot = document.extras['objectives'];
      return _still(
        _objective(
          _part.part.key,
          slot is Map<String, Object?> ? slot[_part.part.key] : null,
          text,
        ),
      );
    }
    if (!text.shows(document.extras['show'])) {
      return _still(HudDrawing.notShown);
    }
    final (DrawnLook look, GlossScoreboardPresentation written) = _look(
      document,
      text,
    );
    if (glossScoreboardIsRefused(written)) {
      return _still(
        HudDrawing.none(
          huiText('Refused: more than 15 rows'),
          caption: <String?>[look.caption(any: document.variants.isNotEmpty)],
        ),
      );
    }
    final GlossScoreboardPresentation board = _withOpenPage(written);
    final List<GlossScoreboardTurn> turns = glossScoreboardTurns(
      board,
      text.person,
      text.ms,
    );
    if (turns.length < 2) {
      _follow(const <_Turn>[], 0);
    } else {
      final Object? layout = board.extras['layout'];
      final Object? pages = layout is Map<String, Object?>
          ? layout['pages']
          : null;
      _follow(<_Turn>[
        for (final (int index, GlossScoreboardTurn turn) in turns.indexed)
          (
            turn.start,
            '${turn.page['id'] ?? index + 1}',
            pages is List<Object?>
                ? pages.indexWhere((Object? page) => identical(page, turn.page))
                : index,
          ),
      ], glossScoreboardRound(turns));
    }
    final GlossScoreboardPresentation shown = shownBoard(board, text);
    final int cut = shown.lines.length - glossBoardMaxLines;
    final List<String?> caption = <String?>[
      look.caption(any: document.variants.isNotEmpty),
      if (cut > 0)
        huiPlural(
          'scoreboard.readout.clipped-lines',
          cut,
          oneEnglish: '{count} line past the 15-line render cap',
          otherEnglish: '{count} lines past the 15-line render cap',
        ),
    ];
    if (shown.lines.isEmpty && shown.title.isEmpty) {
      return HudDrawing.none(
        huiText('No lines are visible for this sample.'),
        caption: caption,
      );
    }
    final HudState state = HudState(
      hotbar: HudHotbar.of(_part.session.sample),
      sidebar: boardSidebar(
        written,
        shown,
        text,
        id: turns.length > 1 ? _title : null,
      ),
    );
    return HudDrawing((double _) => state, caption: caption);
  }

  HudDrawing _still(HudDrawing drawing) {
    _follow(const <_Turn>[], 0);
    return drawing;
  }

  /// The tab list with the column of the objective, or the line under a name.
  HudDrawing _objective(String place, Object? slot, GameText text) {
    if (slot is! Map<String, Object?>) {
      return HudDrawing.none(huiText('Off'));
    }
    if (!text.shows(slot['show'])) return HudDrawing.notShown;
    final Object? refresh = slot['refreshTicks'];
    final GameText now = text.every(refresh is num ? refresh.toInt() : 20);
    final PExpr? value = _expression(slot['value']);
    final bool hearts = '${slot['renderType'] ?? ''}'.toLowerCase() == 'hearts';
    final GlossScoreFormat format =
        GlossScoreFormat.of(slot['format'] as String?) ??
        GlossScoreFormat.number;
    int? of(TabPlayer player) =>
        value == null ||
            !glossShowMatches(
              slot['subjects'],
              scope: player.scope,
              nowMs: now.ms,
            )
        ? null
        : _number(value, player.scope);
    final HudHotbar? hotbar = HudHotbar.of(_part.session.sample);
    if (place == 'belowName') {
      final HudState state = HudState(
        behind: <HudPart>[_name(slot, value, format, now)],
        hotbar: hotbar,
      );
      return HudDrawing((double _) => state);
    }
    final HudTab tab = TabPlayer.plain(
      _part.session.sample,
      points: hearts ? of : null,
      score: hearts
          ? null
          : (TabPlayer player) => switch (of(player)) {
              null => null,
              final int score => boardScore(
                now,
                format,
                '${slot['valueText'] ?? ''}',
                score,
              ),
            },
    );
    final HudState state = HudState(hotbar: hotbar, tab: tab);
    return HudDrawing((double _) => state);
  }

  /// The name of somebody three blocks away. Hearts are for the tab list only.
  HudNameTag _name(
    Map<String, Object?> slot,
    PExpr? value,
    GlossScoreFormat format,
    GameText text,
  ) {
    final TabPlayer player = TabPlayer.sorted(null, _part.session.sample).first;
    final bool counts =
        value != null &&
        glossShowMatches(slot['subjects'], scope: player.scope, nowMs: text.ms);
    return HudNameTag(<HudLine>[
      HudLine.plain(player.name),
      if (counts)
        (boardScore(
                  text,
                  format,
                  '${slot['valueText'] ?? ''}',
                  _number(value, player.scope),
                ) ??
                HudLine.empty)
            .followedBy(HudLine.plain(' '))
            .followedBy(HudLine.of(text.row('${slot['title'] ?? ''}'))),
    ]);
  }

  static PExpr? _expression(Object? written) {
    try {
      return parsePreviewExpr(written is String ? written : 'subject.health');
    } on PExprException {
      return null;
    }
  }

  static int _number(PExpr value, PExprScope scope) {
    try {
      final double number = evalNumber(value, scope);
      return number.isFinite ? number.round() : 0;
    } on PExprException {
      return 0;
    }
  }

  (DrawnLook, GlossScoreboardPresentation) _look(
    GlossScoreboardDoc document,
    GameText text,
  ) {
    final String? open = DrawnLook.openIn(_part);
    final String? id =
        open ?? glossResolveScoreboardVariantId(document, text.person);
    final int at = id == null
        ? -1
        : DrawnLook.indexOf(<String>[
            for (final GlossScoreboardVariant look in document.variants)
              look.id,
          ], id);
    _holder = at < 0
        ? _presentation
        : const JsonPath('variants').at(at).join(_presentation);
    return (
      DrawnLook(at < 0 ? LookSpec.defaultKey : id!, open: open != null),
      at < 0 ? document.presentation : document.variants[at].presentation,
    );
  }

  /// A page that is open in Properties stays on the sidebar, whether it is its
  /// turn or not.
  GlossScoreboardPresentation _withOpenPage(
    GlossScoreboardPresentation written,
  ) {
    final PartRef part = _part.part;
    if (part.group != 'pages') return written;
    // The stage has the context of the whole document.
    final JsonPath? place = _part.session.parts?.find(part)?.context.root;
    if (place == null) return written;
    final Object? page = _part.document.read(place);
    final Object? layout = written.extras['layout'];
    if (page is! Map<String, Object?> || layout is! Map<String, Object?>) {
      return written;
    }
    return GlossScoreboardPresentation(
      title: written.title,
      lines: written.lines,
      hideNumbers: written.hideNumbers,
      extras: <String, Object?>{
        ...written.extras,
        'layout': <String, Object?>{
          ...layout,
          'pages': <Object?>[
            <String, Object?>{...page, 'show': true},
          ],
        },
      },
    );
  }
}
