import '../../logic/scoreboard_layout.dart';
import '../../logic/scoreboard_selection.dart';
import '../../model/gloss_scoreboard.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/sidebar.dart';
import 'board_score.dart';
import 'game_text.dart';

/// The sidebar of [doc] for the person of [text]. Null while it does not show,
/// and for a document that the plugin refuses. [id] answers a press.
HudSidebar? sidebarOf(GlossScoreboardDoc doc, GameText text, {Object? id}) {
  if (!text.shows(doc.extras['show'])) return null;
  final GlossScoreboardPresentation written =
      glossResolveScoreboardPresentation(doc, text.person);
  if (glossScoreboardIsRefused(written)) return null;
  final GlossScoreboardPresentation shown = shownBoard(written, text);
  return shown.lines.isEmpty && shown.title.isEmpty
      ? null
      : boardSidebar(written, shown, text, id: id);
}

/// The page of [board] whose turn it is, with the rows that show.
GlossScoreboardPresentation shownBoard(
  GlossScoreboardPresentation board,
  GameText text,
) {
  // Several pages take turns, and a row can come and go with the time.
  if (board.extras['layout'] case {'pages': final List<Object?> pages}) {
    if (pages.length > 1) text.moves = true;
    for (final Object? page in pages) {
      if (page case {'show': final String show}) text.shows(show);
    }
  }
  for (final GlossScoreboardLine line in board.lines) {
    if (line.show case final String show) text.shows(show);
  }
  return glossResolveScoreboardLayout(board, text.person, text.ms);
}

/// [shown] in letters. [written] says how often each part is refreshed.
HudSidebar boardSidebar(
  GlossScoreboardPresentation written,
  GlossScoreboardPresentation shown,
  GameText text, {
  Object? id,
}) {
  GameText every(String part) =>
      text.every(glossScoreboardRefresh(written, part));
  final GameText names = every('textTicks'), values = every('valueTicks');
  return HudSidebar(
    HudLine.of(every('titleTicks').title(shown.title)),
    <HudScore>[
      for (final (int index, GlossScoreboardLine line)
          in shown.lines.take(glossBoardMaxLines).indexed)
        (
          name: HudLine.of(names.row(line.text)),
          score: boardScore(
            values,
            glossScoreboardFormat(line, hideNumbers: shown.hideNumbers),
            line.value ?? '',
            glossBoardScoreForRow(index),
          ),
        ),
    ],
    id: id,
  );
}
