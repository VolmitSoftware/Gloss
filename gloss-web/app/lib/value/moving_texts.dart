import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../logic/gloss_text.dart';
import '../session/editor_scope.dart';
import '../session/watch.dart';
import '../stage/mc_text_view.dart';
import '../stage/playback.dart';
import '../state/notifier.dart';

/// A function of the expressions that moves a text.
final class MovingText {
  const MovingText(this.name, this._call, {this.takesWords = true});

  /// As it is called in the file.
  final String name;

  /// What stands in the braces. `@` is the place of the words.
  final String _call;
  final bool takesWords;

  /// The function around [words], or around its own name.
  String around([String? words]) {
    final String shown =
        words ?? '${name[0].toUpperCase()}${name.substring(1)}';
    return '{{${_call.replaceAll('@', shown)}}}';
  }

  /// A quote would end the words of the function, and it wants no codes.
  static final RegExp _refused = RegExp(r"""['"\\{}&§<>\[\]|%\n]""");

  /// Around what is selected, or behind it when the function cannot take it.
  CaretText into(CaretText now) =>
      takesWords && now.hasSelection && !_refused.hasMatch(now.selected)
      ? now.insert(around(now.selected))
      : now.replace(now.end, now.end, around());
}

const List<MovingText> movingTexts = <MovingText>[
  MovingText('marquee', "marquee('@', 8, floor(time.seconds * 4))"),
  MovingText('typewriter', "typewriter('@', floor(time.seconds * 6), 8)"),
  MovingText('wipe', "wipe('@', floor(time.seconds * 6))"),
  MovingText('flash', "flash('&e@', '&7@', floor(time.seconds * 2))"),
  MovingText(
    'timeline',
    "timeline([['&a@', 1], ['&b@', 1], ['&d@', 1]], time.seconds)",
  ),
  MovingText('scanner', "scanner('@', '&7', '&f', floor(time.seconds * 6))"),
  MovingText('scramble', "scramble('@', floor(time.seconds * 6))"),
  MovingText(
    'odometer',
    'odometer(0, 250, min(1, mod(time.seconds, 6) / 4), 3)',
    takesWords: false,
  ),
  MovingText('wave', "wave('@', ['&b', '&3', '&9'], floor(time.seconds * 6))"),
];

/// Every moving text as it runs. A press takes it.
class MovingTexts extends StatefulWidget {
  const MovingTexts({required this.onChosen, super.key});

  final void Function(MovingText text) onChosen;

  @override
  State<MovingTexts> createState() => _MovingTextsState();
}

class _MovingTextsState extends State<MovingTexts> {
  Playback? _playback;

  @override
  void dispose() {
    _playback?.moves(this, false);
    super.dispose();
  }

  static const BoxStyle _grid = BoxStyle(
    display: BoxDisplay.grid,
    columns: <Track>[Track.share(1), Track.share(1)],
    columnGap: Length.px(4),
    rowGap: Length.px(4),
  );

  static const BoxStyle _each = BoxStyle(
    minWidth: Length.zero,
    height: Length.px(28),
    padding: Insets.symmetric(horizontal: Length.px(8)),
    corners: BoxCorners.all(Length.px(3)),
    background: mcTextGround,
    overflowX: BoxOverflow.hidden,
    overflowY: BoxOverflow.hidden,
    textAlign: TextAlign.start,
    on: <BoxOn>[BoxOn(BoxWhen.coarsePointer, BoxStyle(height: Length.px(44)))],
  );

  @override
  Widget build(BuildContext context) {
    final Playback playback = _playback ??= EditorScope.of(context).playback
      ..moves(this, true);
    return StyledBox(
      semantics: BoxSemantics(role: BoxRole.group, label: huiText('Effects')),
      styles: const <BoxStyle>[_grid],
      children: <Widget>[
        for (final MovingText text in movingTexts)
          StyledBox(
            tag: BoxTag.button,
            title: text.name,
            semantics: BoxSemantics(label: text.name),
            styles: const <BoxStyle>[_each],
            onTap: () => widget.onChosen(text),
            children: <Widget>[
              Watch<int>(
                on: <Listenable>[playback.everyTick],
                pick: () => playback.ticks.floor(),
                builder: (BuildContext context, int tick) =>
                    McTextView(<GlossLineRender>[
                      renderGlossLine(
                        text.around(),
                        nowMs: tick * millisecondsPerTick,
                      ),
                    ], pixel: 1.5),
              ),
            ],
          ),
      ],
    );
  }
}
