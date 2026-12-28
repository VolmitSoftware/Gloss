/// The player's screen against the results of the plugin's own classes. The
/// files come from `PreviewVectorsTest`.
library;

import 'package:gloss_editor/logic/scoreboard_layout.dart';
import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:gloss_editor/logic/surface_line.dart';
import 'package:gloss_editor/logic/surface_queue.dart';
import 'package:gloss_editor/logic/surface_run.dart';
import 'package:gloss_editor/logic/surface_selection.dart';
import 'package:gloss_editor/logic/tablist_layout_preview.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

import '../vectors/cases.dart';

/// The plugin fills these in itself; the editor asks for them.
VectorCase _whole(Object? document, Set<String> parts) => <String, Object?>{
  for (final String part in parts)
    part: part == 'select'
        ? <String, Object?>{'priority': 0, 'when': 'true'}
        : <String, Object?>{'presentation': <String, Object?>{}},
  ...objectOf(document),
};

const Set<String> _select = <String>{'select'};

void main() {
  _board();
  _surface();
  _tab();
}

void _board() {
  vectors('board-pages', (VectorCase row) {
    final GlossScoreboardPresentation shown = glossResolveScoreboardLayout(
      GlossScoreboardDoc.fromJson(_whole(row['document'], _select))
          .presentation,
      viewer(number(row['health'])),
      whole(row['tick']) * 50,
    );
    expect(shown.title, row['title']);
    expect(<String>[
      for (final GlossScoreboardLine line in shown.lines.take(
        glossBoardMaxLines,
      ))
        line.text,
    ], row['lines']);
  });

  vectors('board-looks', (VectorCase row) {
    final GlossScoreboardDoc document = GlossScoreboardDoc.fromJson(
      _whole(row['document'], _select),
    );
    expect(
      glossResolveScoreboardVariantId(
            document,
            viewer(number(row['health'])),
          ) ??
          '',
      row['look'],
    );
  });
}

void _surface() {
  vectors('surface-policy', (VectorCase row) {
    const SurfacePolicy policy = SurfacePolicy();
    expect(<String, Object?>{
      'mode': policy.mode,
      'preempt': policy.preempt,
      'maxPending': policy.maxPending,
      'overflow': policy.overflow,
      'cooldownTicks': policy.cooldownTicks,
      'deduplicate': policy.deduplicate,
      'expireTicks': policy.expireTicks,
    }, row['policy']);
  });

  vectors('surface-progress', (VectorCase row) {
    expect(
      glossSurfaceProgressValue(
        row['progress'] as String?,
        context: viewer(number(row['health'])),
      ),
      near(row['value']),
    );
  });

  vectors('surface-queue', (VectorCase row) {
    final SurfacePolicy policy = SurfacePolicy.fromJson(row['policy']);
    final SurfaceQueue<String> queue = SurfaceQueue<String>();
    void shows(VectorCase wanted, SurfaceActive<String>? active) {
      expect(active?.request.content, wanted['shown']);
      expect(queue.pendingCount, wanted['waiting']);
    }

    final List<VectorCase> answers = rowsOf(row['answers']);
    for (final (int index, VectorCase offer) in rowsOf(row['offers']).indexed) {
      final int tick = whole(offer['tick']);
      final SurfaceOutcome outcome = queue.offer(
        SurfaceRequest<String>(
          purpose: offer['purpose']! as String,
          content: offer['content']! as String,
          priority: whole(offer['priority']),
          durationTicks: whole(offer['durationTicks']),
          policy: policy,
          value: '',
        ),
        tick,
      );
      expect(outcome.name.toUpperCase(), answers[index]['outcome']);
      shows(answers[index], queue.advance(tick));
    }
    for (final VectorCase later in rowsOf(row['later'])) {
      shows(later, queue.advance(whole(later['tick'])));
    }
  });

  GlossSurfacePresentation shown(GlossSurfaceDoc document) =>
      glossSurfaceEffective(document.surface, document.presentation);

  vectors('surface-times', (VectorCase row) {
    final GlossSurfaceDoc document = GlossSurfaceDoc.fromJson(
      _whole(row['document'], _select),
    );
    expect(
      SurfaceRun.showTicks(document.surface, shown(document)),
      row['showTicks'],
    );
  });

  vectors('title-trigger', (VectorCase row) {
    final GlossSurfaceDoc document = GlossSurfaceDoc.fromJson(
      _whole(row['document'], _select),
    );
    final GlossSurfacePresentation title = shown(document);
    expect(title.trigger, row['trigger']);
    expect(SurfaceRun.repeatEvery(title), row['repeatTicks']);
    expect(SurfaceRun.showTicks(document.surface, title), row['showTicks']);
    final SurfaceTitleTrigger trigger = SurfaceTitleTrigger();
    for (final VectorCase step in rowsOf(row['steps'])) {
      final Object? surface = step['surface'];
      if (surface == null) {
        trigger.forget();
        continue;
      }
      expect(
        trigger.arm(
          surface as String,
          step['look']! as String,
          tick: whole(step['tick']),
          trigger: title.trigger!,
          repeatTicks: SurfaceRun.repeatEvery(title),
        ),
        step['shown'],
        reason: 'tick ${step['tick']}',
      );
    }
  });

  vectors('hud-line', (VectorCase row) {
    final int now = whole(row['nowMs']);
    String plain(String text) =>
        text.replaceAll(RegExp('[§&][0-9a-fk-orx]', caseSensitive: false), '');
    expect(
      composeSurfaceLine(<SurfaceSegment<String>>[
        for (final VectorCase segment in rowsOf(row['segments']))
          if (now - whole(segment['assertedMs']) <= whole(segment['ttlMs']) &&
              plain(segment['text']! as String).trim().isNotEmpty)
            SurfaceSegment<String>(
              segment['text']! as String,
              letters: plain(segment['text']! as String).length,
              slots: <String>[
                for (final String slot in texts(segment['slots']))
                  slot.toLowerCase(),
              ],
              priority: whole(segment['priority']),
              since: whole(segment['sinceMs']),
              owner: '${segment['owner']}',
            ),
      ]).map((SurfaceSegment<String> it) => plain(it.value)).join('  '),
      plain(row['line']! as String),
    );
  });
}

void _tab() {
  vectors('tab-weight', (VectorCase row) {
    expect(glossTabListOrder(number(row['weight'])), row['order']);
  });

  vectors('tab-cells', (VectorCase row) {
    final GlossTabLayout layout = GlossTablistDoc.fromJson(
      _whole(row['document'], const <String>{'headerFooter', 'listNames'}),
    ).layout!;
    final List<GlossTabPreviewCell> cells = glossTabLayoutCells(
      layout,
      const <GlossTabPreviewPlayer>[],
    );
    final List<VectorCase> wanted = rowsOf(row['cells']);
    expect(cells, hasLength(wanted.length));
    for (final (int index, VectorCase cell) in wanted.indexed) {
      // A section takes its cells, which the plugin does later.
      if (cells[index].section != null) continue;
      expect(cells[index].text, cell['text']);
      expect(cells[index].skin, cell['skin']);
      expect(cells[index].ping, cell['ping'] ?? 0);
      expect(cells[index].hat, cell['hat']);
    }
  });

  vectors('tab-sections', (VectorCase row) {
    final List<GlossTabPreviewCell> cells = glossTabLayoutCells(
      GlossTablistDoc.fromJson(
        _whole(row['document'], const <String>{'headerFooter', 'listNames'}),
      ).layout!,
      <GlossTabPreviewPlayer>[
        for (final (int index, VectorCase player) in rowsOf(
          row['players'],
        ).indexed)
          GlossTabPreviewPlayer(
            name: player['name']! as String,
            order: whole(player['order']),
            // The ids are signed numbers on the server.
            place: (player['id']! as String).startsWith('f') ? -1 : index,
            cell: const GlossTabPreviewCell('', 0, face: 'slim/alex'),
            scope: GlossConditionContext(
              variables: <String, Object?>{
                ...objectOf(player['values']),
                'subject.ping': number(
                  objectOf(player['values'])['subject.ping'],
                ),
              },
            ),
          ),
      ],
    );
    final List<String> wanted = <String>[
      ...texts(row['shown']),
      if (row['rest'] != '') row['rest']! as String,
    ];
    expect(
      <String>[for (final GlossTabPreviewCell cell in cells) cell.text],
      <String>[
        ...wanted,
        for (int empty = wanted.length; empty < cells.length; empty++) '',
      ],
    );
  });
}
