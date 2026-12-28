import 'package:arcane_ui/arcane_ui.dart';

import '../kinds/kinds.dart';
import '../logic/gloss_text.dart';
import '../logic/mc_text.dart' show McSpan;
import '../property/property_context.dart';
import '../session/watch.dart';
import '../stage/mc_text_view.dart';
import '../state/notifier.dart';

/// One text as the game draws it for the sample, on one row of a list.
class DrawnLine extends StatelessWidget {
  const DrawnLine(this.text, {required this.context, super.key});

  final String text;
  final PropertyContext context;

  static const BoxStyle _ground = BoxStyle(
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
    minHeight: Length.px(20),
    padding: Insets.symmetric(horizontal: Length.px(6), vertical: Length.px(2)),
    corners: BoxCorners.all(Length.px(3)),
    background: mcTextGround,
    overflowX: BoxOverflow.hidden,
    overflowY: BoxOverflow.hidden,
  );

  @override
  Widget build(BuildContext context) => Watch<int>(
    on: <Listenable>[this.context.session.sample],
    pick: () => this.context.session.sample.revision,
    builder: (BuildContext context, int revision) => StyledBox(
      styles: const <BoxStyle>[_ground],
      children: <Widget>[
        McTextView(<GlossLineRender>[
          renderGlossLine(
            text.split('\n').first,
            animations: this.context.workspace.store.workspaceAnimations,
            emoji: this.context.workspace.store.workspaceEmoji,
            expressionSamples: specOf(this.context.kind)
                .textSamples(this.context),
            richText: _isRich(this.context),
          ),
        ], pixel: 1.5),
      ],
    ),
  );
}

/// Whether the game reads tags such as `<bold>` in the texts of this kind,
/// and not only the codes with `&`.
bool _isRich(PropertyContext context) => !const <String>{
  'scoreboard',
  'tablist',
  'surface',
  'motd',
}.contains(context.kind.name);

/// The letters of a text without its codes, for its name in a list.
String plainText(PropertyContext context, String text) =>
    renderGlossLine(
          text,
          animations: context.workspace.store.workspaceAnimations,
          emoji: context.workspace.store.workspaceEmoji,
          richText: true,
        ).pieces
        .whereType<GlossTextRun>()
        .map((GlossTextRun run) => run.span)
        .map((McSpan span) => span.text)
        .join();
