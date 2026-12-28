import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/bubble_motion.dart';
import '../../model/gloss_bubble_style.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';

/// How a bubble flies: one of six ways, and the calculation of each value.
final List<RowSpec> bubbleMotionRows = <RowSpec>[
  const MotionRow(JsonPath('motion'), Words('Start from')),
  for (final (String path, Words label) in const <(String, Words)>[
    ('translation.x', Words('Translation X')),
    ('translation.y', Words('Translation Y')),
    ('translation.z', Words('Translation Z')),
    ('scale.x', Words('Scale X')),
    ('scale.y', Words('Scale Y')),
    ('scale.z', Words('Scale Z')),
    ('rotation.x', Words('Rotation X')),
    ('rotation.y', Words('Rotation Y')),
    ('rotation.z', Words('Rotation Z')),
    ('opacity', Words('Opacity')),
  ])
    ExpressionRow(
      JsonPath('motion.$path'),
      label,
      result: ExpressionKind.text,
      scope: glossBubbleMotionVariables.toList(),
    ),
];

/// The six ways, by name. The one that the values are now is chosen; other
/// values are "Custom". Choosing one writes all ten values.
final class MotionRow extends RowSpec {
  const MotionRow(super.path, super.label);

  static final Map<Words, Map<String, Object?>> ways =
      <Words, Map<String, Object?>>{
        const Words('Static'): GlossBubbleMotion.identity().toJson(),
        const Words('Runtime fly-away'): GlossBubbleMotion.runtimeDefaults()
            .toJson(),
        const Words('Fly up'): _way(y: '8 * smoothstep(0, 1, t)'),
        const Words('Fade away'): _way(
          y: '1.5 * t',
          opacity: '1 - smoothstep(0.65, 1, t)',
        ),
        const Words('Shrink away'): _way(
          y: '2 * t',
          scale: '1 - smoothstep(0.45, 1, t)',
        ),
        const Words('Arc + fall'): GlossBubbleMotion(
          translation: GlossBubbleMotionVector(
            x: '4 * t',
            y: '5 * sin(pi * t) - 6 * t',
            z: '2 * sin(pi * 2 * t)',
          ),
          scale: _same('1 - 0.35 * t'),
          rotation: GlossBubbleMotionVector(
            x: '45 * t',
            y: '90 * t',
            z: '180 * t',
          ),
          opacity: '1 - smoothstep(0.8, 1, t)',
        ).toJson(),
      };

  static Map<String, Object?> _way({
    required String y,
    String scale = '1',
    String opacity = '1',
  }) => GlossBubbleMotion(
    translation: GlossBubbleMotionVector(x: '0', y: y, z: '0'),
    scale: _same(scale),
    rotation: GlossBubbleMotionVector.rotationDefaults(),
    opacity: opacity,
  ).toJson();

  static GlossBubbleMotionVector _same(String value) =>
      GlossBubbleMotionVector(x: value, y: value, z: value);

  /// Each value has its own row, and its own way back to the default.
  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final int now = _chosen(context);
    return ArcaneSelect(
      id: edit.id,
      ariaLabel: edit.label,
      disabled: edit.locked,
      value: '$now',
      options: <ArcaneSelectOption>[
        if (now < 0) ArcaneSelectOption(label: huiText('Custom'), value: '-1'),
        for (final (int index, Words name) in ways.keys.indexed)
          ArcaneSelectOption(label: name.text, value: '$index'),
      ],
      onChanged: (String option) {
        final int index = int.parse(option);
        if (index >= 0) edit.refuse(edit.write(ways.values.elementAt(index)));
      },
    );
  });

  /// The place of the way that has the values of the document, or -1.
  int _chosen(PropertyContext context) => ways.values.toList().indexWhere(
    (Map<String, Object?> way) => way.entries.every(
      (MapEntry<String, Object?> value) => switch (value.value) {
        final Map<String, Object?> axes => axes.entries.every(
          (MapEntry<String, Object?> axis) =>
              _at(context, '${value.key}.${axis.key}') == axis.value,
        ),
        final Object? opacity => _at(context, value.key) == opacity,
      },
    ),
  );

  Object? _at(PropertyContext context, String key) {
    final JsonPath place = path.join(JsonPath(key));
    return context.value(place) ?? context.defaultAt(place);
  }
}
