import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../model/behavior_authoring.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import 'trigger_kind.dart';

/// Whether a trigger runs. It knows what the event of the trigger carries.
final class TriggerConditionRow extends RowSpec {
  const TriggerConditionRow()
    : super(const JsonPath('when'), const Words('Condition'));

  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    context.value(TriggerKind.path),
  ];

  @override
  Widget build(PropertyContext context) => ConditionRow(
    path,
    label,
    scope: <String>[
      for (final String name in TriggerKind.of(context)?.args ?? <String>[])
        'args.$name',
    ],
  ).build(context);
}

const JsonPath _type = JsonPath('type');

/// The value of a state until an action sets another one, in the shape that
/// its type asks for.
final class StateDefaultRow extends RowSpec {
  const StateDefaultRow()
    : super(const JsonPath('default'), const Words('Default'));

  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    context.value(_type),
  ];

  @override
  Widget build(PropertyContext context) => switch (context.text(_type)) {
    'number' => NumberRow(
      path,
      label!,
      fallback: 0,
      rule: const NumberRule(decimals: 6, optional: true),
    ),
    'boolean' => SwitchRow(path, label!, fallback: false),
    _ => TextRow(path, label),
  }.build(context);

  /// Gives a state another type. A default that means nothing in the new type
  /// goes with the old one.
  static String? changeType(PropertyContext state, Object? type) {
    final Object? stored = state.value(JsonPath.document);
    if (stored is! Map<String, Object?>) return null;
    final Map<String, Object?> next = <String, Object?>{
      ...stored,
      'type': type,
    };
    if (stored.containsKey('default')) {
      final Object? value = BehaviorStateDeclaration.read(next)
          ?.resolvedDefault;
      if (value == null) {
        next.remove('default');
      } else {
        next['default'] = value;
      }
    }
    return state.document.write(state.root, next, step: 'change type');
  }
}
