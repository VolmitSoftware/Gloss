import 'dart:convert';

import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:gloss_editor/config/gloss_json_schema.dart';
import 'package:gloss_editor/logic/json_schema.dart';
import 'package:gloss_editor/logic/scoreboard_layout.dart';
import 'package:gloss_editor/logic/scoreboard_validation.dart';
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/model/gloss_scoreboard.dart';
import 'package:test/test.dart';

const String _fixture = '''{
  "schemaVersion":2,"revision":7,"select":{"when":"true"},
  "presentation":{"title":"Base","lines":[{"section":"stats"}],
    "layout":{"custom":{"nested":[1,2]},"overflow":"truncate",
      "sections":{"stats":[{"text":"Health","id":"health","value":"20","custom":"row"}],"wrapper":[{"section":"stats"}]},
      "pages":[{"id":"one","lines":[{"section":"stats"}],"durationTicks":2,"custom":"page"},
               {"id":"two","title":"","lines":["Second"],"durationTicks":3}],
      "refresh":{"valueTicks":2,"custom":"refresh"}}},
  "variants":[{"id":"staff","when":"viewer.op","presentation":{"title":"Staff","lines":["Staff row"],"layout":{"custom":"variant"}}}],
  "objectives":{"custom":"objectives","belowName":{"title":"Health","value":"subject.health","custom":{"nested":true}}}
}''';

void main() {
  test('native objective completion offers the exact contract enums', () {
    for (final String slot in <String>['playerList', 'belowName']) {
      for (final MapEntry<String, List<String>> field in <String, List<String>>{
        'renderType': <String>['integer', 'hearts'],
        'format': <String>['number', 'blank', 'fixed', 'styled'],
        'conflict': <String>['yield', 'override'],
      }.entries) {
        final GlossJsonField schema = glossJsonFieldAt(
          glossScoreboardJsonSchema,
          <JsonPathStep>[
            const JsonPathStep.key('objectives'),
            JsonPathStep.key(slot),
            JsonPathStep.key(field.key),
          ],
        )!;
        expect(
          schema.values.map(
            (GlossJsonValue value) => jsonDecode(value.literal),
          ),
          field.value,
        );
      }
    }
  });

  test('page order, durations and explicit blank titles drive preview', () {
    final GlossScoreboardDoc doc = decodeGlossScoreboardDoc(_fixture);
    final List<Object?> pages =
        (doc.presentation.extras['layout']! as Map<String, Object?>)['pages']!
            as List<Object?>;
    pages.insert(0, pages.removeAt(1));
    final GlossConditionContext viewer = GlossConditionContext();
    expect(glossResolveScoreboardLayout(doc.presentation, viewer, 0).title, '');
    expect(
      glossResolveScoreboardLayout(
        doc.presentation,
        viewer,
        100,
      ).lines.single.text,
      'Second',
    );
    expect(
      glossResolveScoreboardLayout(doc.presentation, viewer, 150).title,
      'Base',
    );
    for (final Object? page in pages) {
      (page! as Map<String, Object?>)['show'] = false;
    }
    expect(
      glossResolveScoreboardLayout(
        doc.presentation,
        viewer,
        150,
      ).lines.single.text,
      'Health',
    );
  });

  test('malformed raw settings remain importable', () {
    final GlossScoreboardDoc doc = decodeGlossScoreboardDoc(_fixture);
    for (final Object bad in <Object>[
      <String, Object?>{'pages': 'bad'},
      <String, Object?>{
        'refresh': <String, Object?>{'textTicks': 1.5},
      },
      <String, Object?>{
        'sections': <String, Object?>{'one': 'bad'},
      },
      <String, Object?>{
        'pages': <Object>[
          <String, Object?>{'id': 'one', 'title': 42},
        ],
      },
    ]) {
      doc.presentation.extras['layout'] = bad;
      expect(
        decodeGlossScoreboardDoc(encodeGlossScoreboardDoc(doc))
            .presentation
            .extras['layout'],
        bad,
      );
      expect(
        validateScoreboardDoc(doc)
            .where((HuiIssue issue) => issue.severity == HuiSeverity.error),
        isNotEmpty,
      );
    }
  });

  test('native objectives validate enums, expression syntax, conditions and cadence', () {
    final GlossScoreboardDoc doc = decodeGlossScoreboardDoc(_fixture);
    doc.extras['objectives'] = <String, Object?>{
      'playerList': <String, Object?>{
        'title': 42,
        'value': 'subject.health +',
        'renderType': 'text',
        'format': 'rainbow',
        'valueText': '{{ 1 + }}',
        'show': 42,
        'subjects': '5',
        'refreshTicks': 0,
        'conflict': 'merge',
      },
    };
    final Set<String> paths = validateScoreboardDoc(doc)
        .where((HuiIssue issue) => issue.severity == HuiSeverity.error)
        .map((HuiIssue issue) => issue.path)
        .toSet();
    for (final String field in <String>[
      'title',
      'value',
      'renderType',
      'format',
      'show',
      'subjects',
      'refreshTicks',
      'conflict',
    ]) {
      expect(paths, contains(r'$.objectives.playerList.' + field));
    }
    expect(
      validateScoreboardDoc(doc).any(
        (HuiIssue issue) => issue.path == r'$.objectives.playerList.valueText',
      ),
      isTrue,
    );
    doc.extras['objectives'] = <String, Object?>{
      'playerList': <String, Object?>{
        'value': 'subject.health',
        'renderType': 'HEARTS',
        'format': 'fixed',
        'valueText': '{{ subject.health }}',
        'show': true,
        'subjects': 'subject.world == viewer.world',
        'refreshTicks': 72000,
        'conflict': 'OVERRIDE',
      },
      'belowName': <String, Object?>{},
    };
    expect(validateScoreboardDoc(doc), isEmpty);
  });

  test('native objective containers and refresh upper bound are checked', () {
    final GlossScoreboardDoc doc = decodeGlossScoreboardDoc(_fixture);
    doc.extras['objectives'] = false;
    expect(validateScoreboardDoc(doc).single.path, r'$.objectives');
    doc.extras['objectives'] = <String, Object?>{'belowName': 'bad'};
    expect(validateScoreboardDoc(doc).single.path, r'$.objectives.belowName');
    doc.extras['objectives'] = <String, Object?>{
      'belowName': <String, Object?>{'refreshTicks': 72001},
    };
    expect(
      validateScoreboardDoc(doc).single.path,
      r'$.objectives.belowName.refreshTicks',
    );
  });
}
