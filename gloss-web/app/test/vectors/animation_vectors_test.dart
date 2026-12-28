@TestOn('vm')
library;

import 'package:gloss_editor/logic/gloss_animation_playback.dart';
import 'package:gloss_editor/logic/real_drop_animation.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

import 'cases.dart';

void main() {
  vectors('animation-frame', (VectorCase row) {
    final GlossAnimationDoc doc = GlossAnimationDoc(
      mode: row['mode']! as String,
      frameIntervalMs: whole(row['intervalMs']),
      frames: texts(row['frames']),
    );
    expect(<int>[
      for (final Object? time in row['times']! as List<Object?>)
        glossAnimationFrameIndexAt(doc, row['id']! as String, whole(time)),
    ], row['shown']);
  });

  vectors('easing', (VectorCase row) {
    expect(
      realDropAnimationEase(
        GlossRealDropAnimationEasing.parse(row['easing']! as String),
        number(row['progress']),
      ),
      near(row['value']),
    );
  });
}
