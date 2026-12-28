import '../../logic/scoreboard_layout.dart';
import '../../stage/hud/hud_text.dart';
import 'game_text.dart';

/// The number at the end of a row, as the client writes it. Null leaves the
/// place empty.
HudLine? boardScore(
  GameText text,
  GlossScoreFormat format,
  String value,
  int score,
) => switch (format) {
  GlossScoreFormat.blank => null,
  // The styles of the client: its own one is red, an empty one is white.
  GlossScoreFormat.plain => HudLine.plain('$score', color: 0xFF5555),
  GlossScoreFormat.number => HudLine.plain('$score', color: 0xFFFFFF),
  GlossScoreFormat.fixed => HudLine.of(text.row(value)),
  GlossScoreFormat.styled => _styled(text, value, score),
};

/// Only a text of one piece gives its style to the number.
HudLine _styled(GameText text, String value, int score) {
  final HudLine line = HudLine.of(text.row('$value$score'));
  return line.runs.length == 1
      ? HudLine(<HudRun>[line.runs.single.withText('$score')])
      : HudLine.plain('$score', color: 0xFFFFFF);
}
