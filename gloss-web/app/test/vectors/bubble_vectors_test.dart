import 'package:gloss_editor/logic/bubble_lines.dart';
import 'package:gloss_editor/logic/bubble_motion.dart';
import 'package:gloss_editor/logic/bubble_shimmer.dart';
import 'package:gloss_editor/logic/bubble_stack_math.dart';
import 'package:gloss_editor/logic/world_choice.dart';
import 'package:gloss_editor/model/gloss_bubble_style.dart';
import 'package:test/test.dart';

import 'cases.dart';

/// The display turns the same way for angles a full turn apart.
double _turn(Object? degrees) => number(degrees) % 360;

List<int> _lines(Object? stack) => (stack! as List<Object?>).cast<int>();

void main() {
  vectors('bubble-motion', (VectorCase row) {
    final GlossBubbleMotionContext moment = GlossBubbleMotionContext.at(
      ageMs: whole(row['ageMs']),
      lifetimeMs: whole(row['lifetimeMs']),
      index: whole(row['index']),
      lineCounts: _lines(row['stack']),
      spread: number(row['distance']),
      seed: number(row['seed']),
    );
    expect(moment.stackY, near(row['stackY']));
    final GlossBubbleMotionFrame frame = GlossBubbleMotionProgram.compile(
      GlossBubbleMotion.fromJson(row['motion']),
    ).evaluate(moment);
    final VectorCase shown = objectOf(row['shown']);
    expect(<double>[
      frame.translationX,
      frame.translationY,
      frame.translationZ,
    ], nearAll(row['at']));
    expect(
      <double>[frame.scaleX, frame.scaleY, frame.scaleZ],
      <Matcher>[
        near(shown['scaleX']),
        near(shown['scaleY']),
        near(shown['scaleZ']),
      ],
    );
    expect(
      <double>[frame.rotationX, frame.rotationY, frame.rotationZ],
      <Matcher>[
        near(_turn(shown['rotationXDegrees'])),
        near(_turn(shown['rotationYDegrees'])),
        near(_turn(shown['rotationZDegrees'])),
      ],
    );
    expect(frame.opacity, near(shown['opacity']));
  });

  vectors('bubble-wrap', (VectorCase row) {
    expect(
      glossBubbleWrap(
        row['text']! as String,
        whole(row['width']),
        renderedPrefix: row['prefix']! as String,
      ),
      texts(row['lines']).join('\n'),
    );
  });

  vectors('bubble-stack', (VectorCase row) {
    final List<int> stack = _lines(row['stack']);
    expect(<double>[
      for (int index = 0; index < stack.length; index++)
        glossBubbleStackY(number(row['distance']), index, stack),
    ], nearAll(row['y']));
  });

  vectors('bubble-shimmer', (VectorCase row) {
    final GlossBubbleShimmer shimmer = GlossBubbleShimmer.fromJson(
      row['shimmer'],
    );
    const String text = '§bhello §lworld\nagain';
    final int? band = glossBubbleShimmerBandIndex(
      shimmer,
      input: text,
      ageMs: whole(row['ageMs']),
      lifetimeMs: whole(row['lifetimeMs']),
    );
    expect(band, row['band']);
    expect(
      glossBubbleApplyShimmer(text, shimmer, band),
      texts(row['lines']).join('\n'),
    );
  });

  vectors('bubble-choice', (VectorCase row) {
    final String? chosen = row['chosen'] as String?;
    expect(
      bubbleStyle(
        <String, GlossBubbleStyleDoc>{
          for (final VectorCase style in rowsOf(row['styles']))
            style['id']! as String: GlossBubbleStyleDoc(
              select: style['when'] == null
                  ? null
                  : GlossBubbleSelect(
                      priority: whole(style['priority']),
                      when: style['when']! as String,
                    ),
            ),
        },
        scopeOf(
          row['values'],
          permissions: <String>{
            if (row['allowed']! as bool) 'gloss.bubbles.style.$chosen',
          },
        ),
        chosen: chosen,
      ),
      row['style'],
    );
  });
}
