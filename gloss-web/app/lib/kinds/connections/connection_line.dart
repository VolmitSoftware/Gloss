import '../../logic/connections_selection.dart';
import '../../logic/scoreboard_selection.dart';
import '../../model/gloss_connections.dart';
import '../../stage/hud/hud_text.dart';
import '../scoreboard/game_text.dart';

/// The line in chat when [name] comes or goes: [event] is `join`, `firstJoin`
/// or `leave`. It is the one of the game when [doc] has none, and null when it
/// announces nothing. [id] answers a press.
HudLine? connectionLine(
  GlossConnectionsDoc doc,
  String event,
  String name,
  GameText text, {
  Object? id,
}) {
  final HudLine? line = connectionSaid(doc, event, name, text).line;
  return id == null ? line : line?.tagged(id);
}

/// The line, and where it stands in [doc]: its section, and the place of its
/// look there. Below 0 it is the Default look, null is the line of the game.
/// [openLook] gives a look that shows whatever its condition says.
({HudLine? line, String section, int? look}) connectionSaid(
  GlossConnectionsDoc doc,
  String event,
  String name,
  GameText text, {
  int? Function(String section)? openLook,
}) {
  final Map<String, Object> who = <String, Object>{'subject.name': name};
  final GlossConditionContext person = text.context.session.sample.condition(
    more: who,
  );
  final GlossConnectionLine said = glossConnectionLine(
    doc,
    event,
    subject: person,
    reader: person,
  );
  if (!said.announced) {
    return (
      line: HudLine.plain(
        event == 'leave' ? '$name left the game' : '$name joined the game',
        color: 0xFFFF55,
      ),
      section: said.section,
      look: null,
    );
  }
  final int look = openLook?.call(said.section) ?? said.look;
  final String words = look < 0
      ? said.text
      : doc.section(said.section).variants[look].presentation.text;
  return (
    line: words.isEmpty
        ? null
        : HudLine.of(text.line(words, samples: text.samplesWith(who))),
    section: said.section,
    look: look,
  );
}
