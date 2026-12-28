import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../config/kind_groups.dart' show kindSingular;
import '../../doctype/doctype.dart';
import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../library/row_parts.dart';
import '../../session/editor_scope.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../state/notifier.dart';
import '../world_play.dart';
import '../world_sight.dart';
import '../world_visit.dart';

/// Where a workspace with little to see offers the example set: in the meadow
/// while nothing at all stands there, else under the list.
enum ExampleOffer {
  picture,
  list;

  static const int _few = 3;

  static ExampleOffer? of(EditorSession session, List<SightRow> rows) =>
      rows.length > _few || !session.documents.canOpenExamples
      ? null
      : rows.any((SightRow row) => row.state == SightState.shown)
      ? list
      : picture;
}

/// Every document of the workspace: what the player sees of it, or why he sees
/// nothing, with the one press that changes that.
class WorldList extends StatelessWidget {
  const WorldList({super.key});

  static const double _row = 44;

  static const BoxStyle _foot = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    shrink: 0,
    padding: Insets.all(Length.px(8)),
  );

  static String _wordOf(SightState state) => switch (state) {
    SightState.shown => huiText('Shown'),
    SightState.waits => huiText('Waiting'),
    SightState.hidden => huiText('Not shown'),
  };

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final WorldVisit visit = WorldVisit.of(session);
    return Watch<WorldPlay?>(
      on: <Listenable>[visit],
      pick: () => visit.play,
      builder: (BuildContext context, WorldPlay? play) => play == null
          ? const SizedBox.shrink()
          : Watch<(List<SightRow>, int)>(
              on: <Listenable>[play, session.ui],
              pick: () => (play.rows, session.ui.groupRevision),
              builder: (BuildContext context, (List<SightRow>, int) seen) =>
                  _list(session, play, seen.$1),
            ),
    );
  }

  static Widget _list(
    EditorSession session,
    WorldPlay play,
    List<SightRow> rows,
  ) {
    final List<(SightState, SightRow?)> lines = <(SightState, SightRow?)>[];
    final Map<SightState, int> counts = <SightState, int>{};
    for (final SightState state in SightState.values) {
      final List<SightRow> own = rows
          .where((SightRow row) => row.state == state)
          .toList(growable: false);
      if (own.isEmpty) continue;
      counts[state] = own.length;
      lines
        ..add((state, null))
        ..addAll(<(SightState, SightRow?)>[
          if (_isOpen(session, state))
            for (final SightRow row in own) (state, row),
        ]);
    }
    return StyledBox(
      styles: const <BoxStyle>[listRoom],
      children: <Widget>[
        WorkLongList(
          label: huiText('What you see'),
          words: KitWords.list,
          rowHeight: _row,
          ids: <String>[
            for (final (SightState state, SightRow? row) in lines)
              row == null ? _group(state) : 'world-row-${row.id}',
          ],
          row: (int at) => switch (lines[at]) {
            (final SightState state, null) => _head(
              session,
              state,
              counts[state]!,
            ),
            (_, final SightRow row) => _document(session, play, row),
          },
        ),
        if (ExampleOffer.of(session, rows) == ExampleOffer.list)
          StyledBox(
            styles: const <BoxStyle>[_foot],
            children: <Widget>[
              Button.outline(
                label: huiText('Open the example set'),
                size: ButtonSize.sm,
                onPressed: session.documents.openExamples,
              ),
            ],
          ),
      ],
    );
  }

  static String _group(SightState state) => 'world-${state.name}';
  static bool _isOpen(EditorSession session, SightState state) =>
      session.ui.groupOpen(_group(state)) ?? true;

  static WorkRow _head(EditorSession session, SightState state, int count) =>
      WorkRow(
        name: _wordOf(state),
        content: RowText(_wordOf(state), strong: true),
        expanded: _isOpen(session, state),
        onExpand: (bool open) => session.ui.setGroup(_group(state), open),
        marks: <Widget>[WorkCount(count)],
      );

  static WorkRow _document(
    EditorSession session,
    WorldPlay play,
    SightRow row,
  ) {
    final Sighting? sighting = play.run.sight[row.id];
    if (sighting == null) return WorkRow(name: row.title);
    final String kind = kindSingular(sighting.reading.document.kind);
    return WorkRow(
      name: row.title,
      leading: DocumentTypeRegistry.of(sighting.reading.document.kind)
          .railIcon(),
      note: row.state == SightState.shown && row.reason == huiText('Shown')
          ? kind
          : '$kind · ${row.reason}',
      onTap: () => _see(session, play, sighting),
      keepsTools: row.remedy != null,
      tools: <Widget>[
        if (row.remedy case final String remedy)
          Button.outline(
            label: remedy,
            size: ButtonSize.sm,
            onPressed: () => _act(session, play, sighting),
          ),
        IconButton(
          icon: ArcaneIcon.settings2(size: IconSize.sm),
          size: ButtonSize.iconSm,
          tooltip: huiText('Settings of {name}', <String, Object?>{
            'name': row.title,
          }),
          onPressed: () => session.pickInWorld(row.id),
        ),
      ],
    );
  }

  /// Turns to it. What has no place in the world shows its settings.
  static void _see(EditorSession session, WorldPlay play, Sighting sighting) {
    if (play.see(sighting)) {
      session.ui.frontPage = null;
    } else {
      session.pickInWorld(sighting.reading.id);
    }
  }

  static void _act(EditorSession session, WorldPlay play, Sighting sighting) {
    if (play.help(sighting)) {
      session.ui.frontPage = null;
    } else {
      session.documents.open(sighting.reading.id);
    }
  }
}
