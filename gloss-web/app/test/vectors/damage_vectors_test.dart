import 'package:gloss_editor/logic/damage_gates.dart';
import 'package:gloss_editor/logic/damage_indicator_preview.dart';
import 'package:gloss_editor/logic/world_choice.dart';
import 'package:gloss_editor/model/gloss_damage_indicators.dart';
import 'package:gloss_editor/model/gloss_health_bar.dart';
import 'package:test/test.dart';

import 'cases.dart';

void main() {
  vectors('damage-motion', (VectorCase row) {
    final DamageIndicatorPreviewFrame frame = damageIndicatorFrame(
      presentation: GlossDamageIndicatorPresentation.fromJson(
        <String, Object?>{
          'format': '{amount}',
          for (final String part in <String>['offset', 'motion', 'transform'])
            part: row[part],
        },
        path: r'$',
        fallback: GlossDamageIndicatorPresentation.damageDefaults(),
      ),
      lifetimeMs: whole(row['lifetimeMs']),
      elapsedMs: whole(row['elapsedMs']),
      angle: number(row['angle']),
    );
    final List<double> feet = numbers(row['feet']);
    expect(<double>[
      feet[0] + frame.x,
      feet[1] + frame.y,
      feet[2] + frame.z,
    ], nearAll(row['at']));
    expect(frame.rollDegrees, near(row['spin']));
    expect(frame.scale, near(row['scale']));
    expect(frame.opacity, near(row['opacity']));
  });

  vectors('damage-amount', (VectorCase row) {
    expect(
      formatDamageIndicatorAmount(
        number(row['amount']),
        whole(row['decimals']),
      ),
      row['text'],
    );
  });

  vectors('damage-joining', (VectorCase row) {
    final DamageGates gates = DamageGates(
      GlossDamageIndicatorLimits.fromJson(row['limits']),
      most: whole(row['maxActive']),
    );
    final List<List<double>> hits = <List<double>>[
      for (final Object? hit in row['hits']! as List<Object?>) numbers(hit),
    ];
    final List<List<num>> shown = <List<num>>[];
    for (int tick = 0; tick <= 40; tick++) {
      for (final DamageShown number in gates.advance(tick)) {
        shown.add(<num>[tick, int.parse(number.entity), number.amount]);
      }
      for (final List<double> hit in hits) {
        if (hit[0] == tick) gates.hit('${hit[1].toInt()}', -hit[2], tick);
      }
    }
    expect(shown, row['shown']);
  });

  vectors('damage-looks', (VectorCase row) {
    final GlossDamageIndicatorsDoc doc = GlossDamageIndicatorsDoc.fromJson(
      row['document'],
    );
    final GlossDamageIndicatorStyle style = row['part'] == 'damage'
        ? doc.damage
        : doc.healing;
    final String? shown = damagePresentation(
      style,
      viewer(number(row['health'])),
    )?.format;
    expect(shown == 'base' ? '' : shown, row['look']);
  });

  vectors('health-bar', (VectorCase row) {
    expect(
      GlossHealthBar.fromJson(row['style']).render(
        whole(row['segments']),
        number(row['health']),
        number(row['maximum']),
        number(row['previous']),
      ),
      row['bar'],
    );
  });

  vectors('health-number', (VectorCase row) {
    expect(
      GlossHealthBar(decimals: whole(row['decimals']))
          .number(number(row['value'])),
      row['text'],
    );
  });
}
