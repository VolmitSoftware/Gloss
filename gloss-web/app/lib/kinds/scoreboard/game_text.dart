/// What the kinds on the screen of the game have in common: the texts of a
/// document as the sample sees them, and the look that is drawn.
library;

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_show.dart';
import '../../logic/gloss_text.dart';
import '../../logic/mc_text.dart';
import '../../logic/preview_expr_functions.dart' show GlyphFunctions;
import '../../logic/scoreboard_selection.dart';
import '../../logic/text/glyph_sheet.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/mc_text_view.dart';
import '../../stage/sample.dart';
import '../../state/editor_store.dart';
import '../leaderboard/sample_board.dart';
import '../strings/workspace_strings.dart';

/// The texts and the conditions of the open document for one moment.
///
/// It notes in [moves] whether anything it was asked for changes with the
/// time, so a stage without animations stands still.
final class GameText {
  GameText(
    this.context,
    this.ms, {
    this.hasPack = true,
    this.values = const <String, Object>{},
  }) : _whole = null,
       _same = null;

  GameText._(GameText whole, this.ms)
    : context = whole.context,
      hasPack = whole.hasPack,
      values = whole.values,
      _whole = whole,
      _same = whole;

  GameText._knowing(GameText whole, Map<String, Object> more)
    : context = whole.context,
      ms = whole.ms,
      hasPack = whole.hasPack,
      values = <String, Object>{...whole.values, ...more},
      _whole = whole,
      _same = null;

  final PropertyContext context;

  /// The time of the server in milliseconds.
  final int ms;

  /// Whether the player has loaded the resource pack of the server, which a
  /// server without glyphs does not have.
  final bool hasPack;

  /// Variables that the sample does not know.
  final Map<String, Object> values;

  /// What this one was made from, and the same when it knows as much.
  final GameText? _whole, _same;

  bool get moves => _whole?.moves ?? _moves;
  bool _moves = false;
  set moves(bool value) =>
      _whole == null ? _moves = value : _whole.moves = value;

  /// Something still comes to rest by itself. Nobody has to stop that.
  bool settles = false;

  /// The same texts as the server reads them when it does so every [ticks],
  /// or each time for null.
  GameText every(int? ticks) => ticks == null || ticks <= 1
      ? this
      : GameText._(this, ms - ms % (ticks * 50));

  /// The same texts for who knows [more] variables.
  GameText knowing(Map<String, Object> more) =>
      more.isEmpty ? this : GameText._knowing(this, more);

  EditorStore get store => context.workspace.store;

  /// The sample as the one who looks.
  late final GlossConditionContext person =
      _same?.person ?? context.session.sample.condition(more: _known);
  late final GlossTextExpressionSamples _texts =
      _same?._texts ?? samplesWith(const <String, Object>{});

  Map<String, Object> get _known => <String, Object>{
    ...knownOf(context.session, store),
    ...values,
  };

  /// The sample with other values for some variables, such as the name of
  /// somebody who joins.
  GlossTextExpressionSamples samplesWith(Map<String, Object> more) => samplesOf(
    context.session,
    store,
    more: <String, Object>{...values, ...more},
    hasPack: hasPack,
  );

  /// The variables that the workspace adds to the sample.
  static Map<String, Object> knownOf(
    EditorSession session,
    EditorStore store,
  ) => SampleBoards.valuesOf(store, session.sample);

  /// What the texts of a workspace read, for who has no [GameText].
  static GlossTextExpressionSamples samplesOf(
    EditorSession session,
    EditorStore store, {
    Map<String, Object> more = const <String, Object>{},
    bool hasPack = true,
  }) {
    final Sample sample = session.sample;
    return GlossTextExpressionSamples(
      placeholders: sample.placeholders,
      names: store.workspaceNames,
      values: <String, Object>{
        ...sample.variables,
        ...knownOf(session, store),
        ...more,
      },
      glyphs: glyphsOf(store, hasPack: hasPack),
      strings: WorkspaceStrings.of(store, session.catalogs.previewLang),
    );
  }

  /// The glyphs of the workspace for a player with or without its pack.
  static GlyphFunctions glyphsOf(EditorStore store, {bool hasPack = true}) {
    final GlyphSheet sheet = store.workspaceGlyphs;
    return GlyphFunctions(
      sheet: sheet,
      loaded: hasPack && (sheet.glyphs.isNotEmpty || sheet.spaces.isNotEmpty),
    );
  }

  /// A text that Gloss sends, written once.
  HudLine read(String raw, {int color = mcDefaultTextColor}) =>
      HudLine.of(line(raw, rich: true, color: color));

  /// [message] as somebody typed it into the chat.
  HudLine typed(String message) => HudLine.spans(
    glossTypedSpans(
      message,
      store.workspaceEmoji,
      glyphs: _texts.glyphs,
      nowMs: ms,
      scope: person,
    ),
  );

  /// One text. A line break in it stays in the line, see [lines].
  GlossLineRender line(
    String raw, {
    bool rich = false,
    bool viewerAware = true,
    int color = mcDefaultTextColor,
    GlossTextExpressionSamples? samples,
  }) => seen(
    raw,
    renderGlossLine(
      raw,
      animations: store.workspaceAnimations,
      emoji: store.workspaceEmoji,
      nowMs: ms,
      viewerAware: viewerAware,
      richText: rich,
      defaultColor: color,
      expressionSamples: samples ?? _texts,
    ),
  );

  /// The lines of one text. The style of a line goes on in the next one, as
  /// it does in the game.
  List<GlossLineRender> lines(
    String raw, {
    bool viewerAware = true,
    int color = mcDefaultTextColor,
    GlossTextExpressionSamples? samples,
  }) => glossDisplayLines(
    line(raw, viewerAware: viewerAware, color: color, samples: samples),
  );

  /// The title of a sidebar, with the limits of the game.
  GlossLineRender title(String raw) => seen(
    raw,
    renderGlossScoreboardTitle(
      raw,
      animations: store.workspaceAnimations,
      emoji: store.workspaceEmoji,
      nowMs: ms,
      expressionSamples: _texts,
    ),
  );

  /// A row of a sidebar, with the limits of the game.
  GlossLineRender row(String raw) => seen(
    raw,
    renderGlossScoreboardLine(
      raw,
      animations: store.workspaceAnimations,
      emoji: store.workspaceEmoji,
      nowMs: ms,
      expressionSamples: _texts,
    ),
  );

  /// [drawn] is what [raw] became, for a text that was drawn elsewhere.
  GlossLineRender seen(String raw, GlossLineRender drawn) {
    if (!moves &&
        (glossTextRequiresFastRefresh(raw) ||
            McTextView.moves(<GlossLineRender>[drawn]) &&
                drawn.expressions.isEmpty)) {
      moves = true;
    }
    return drawn;
  }

  /// Whether a show condition holds, for [viewer] or for the sample.
  bool shows(
    Object? show, {
    GlossConditionContext? viewer,
    bool viewerAware = true,
  }) {
    if (show is String && show.contains('time.')) moves = true;
    return glossShowMatches(
      show,
      scope: viewer ?? person,
      nowMs: ms,
      viewerAware: viewerAware,
    );
  }
}

/// What a text says without its colours, for a list. The first frame stands for
/// an animation.
String plainGlossText(String raw) =>
    plainGlossLine(renderGlossLine(raw, viewerAware: false));

String plainGlossLine(GlossLineRender line) => <String>[
  for (final GlossTextPiece piece in line.pieces)
    switch (piece) {
      GlossTextRun(:final McSpan span) => span.text,
      GlossPlaceholderChip(:final String token) => token,
      GlossMetricChip(:final String token) => token,
    },
].join().replaceAll('\n', ' ');

/// Which look a stage draws, and why: the one that is open in Properties, or
/// the one whose condition holds for the sample.
final class DrawnLook {
  const DrawnLook(this.id, {required this.open});

  /// Empty for Default.
  final String id;
  final bool open;

  bool get isDefault => id == LookSpec.defaultKey;

  String get name => isDefault ? huiText('Default') : id;

  /// The key of the look in the list [group] that is open, itself or with a
  /// part of it. Null while none is.
  static String? openIn(PropertyContext context, [String group = 'looks']) {
    for (PartRef? part = context.part; part != null; part = part.within) {
      if (part.group == group) return part.key;
    }
    return null;
  }

  /// The place in [looks] that [key] names: an id, or a number for a look
  /// without one.
  static int indexOf(List<String> looks, String key) {
    final int at = looks.indexOf(key);
    if (at >= 0) return at;
    final int? place = int.tryParse(key);
    return place == null || place >= looks.length ? -1 : place;
  }

  /// For the bar of the stage. A document without looks has nothing to say
  /// about them while none is open.
  String? caption({required bool any}) => !open && !isDefault
      ? huiText('{look}, by its condition', <String, Object?>{'look': name})
      : open || any
      ? name
      : null;
}
