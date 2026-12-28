import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../config/defaults.dart' show createDefaultAction;
import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../condition_row.dart';
import '../inner_rows.dart';
import '../kept_values.dart';
import '../type_select.dart';
import 'action_kinds.dart';

/// Said of a navigation that has others below it.
String get navigationIsLast => huiText(
  'Navigation is terminal: actions below it in this list do not run.',
);

/// The settings of one action: what every one has, then those of its type.
class ActionBody extends StatelessWidget {
  const ActionBody(
    this.action, {
    required this.clicks,
    required this.calls,
    required this.inputs,
    required this.isLast,
    required this.depth,
    super.key,
  });

  final PropertyContext action;
  final bool clicks, calls;

  /// What its conditions can read of the dialogs around it.
  final List<String> inputs;
  final bool isLast;
  final int depth;

  static const RowSpec _click = ChoiceRow(
    JsonPath('trigger'),
    Words('Click trigger'),
    help: 'action.trigger',
    menu: true,
    options: <Choice>[
      ('any', Words('Any click')),
      ('left_click', Words('Left click')),
      ('right_click', Words('Right click')),
      ('shift_left_click', Words('Sneak + left click')),
      ('shift_right_click', Words('Sneak + right click')),
    ],
  );
  static const RowSpec _cooldown = TimeRow(
    JsonPath('cooldownTicks'),
    Words('Cooldown'),
    advanced: true,
    rule: NumberRule(min: 0, max: 72000, whole: true, optional: true),
  );
  static const RowSpec _at = TimeRow(
    JsonPath('atTicks'),
    Words('At ticks'),
    advanced: true,
    rule: NumberRule(min: 0, max: 1728000, whole: true, optional: true),
  );

  /// Whether the action is a step of a sequence, which can wait for its time.
  bool get _isStep {
    final JsonPath list = action.root.parent!;
    return list.last == 'steps' &&
        action.document.read(list.parent!.key('type')) == 'sequence';
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, Object?> value =
        action.value(JsonPath.document)! as Map<String, Object?>;
    final Object? type = value['type'];
    final List<RowSpec> rows = <RowSpec>[
      ActionTypeRow(calls: calls),
      if (clicks) _click,
      ConditionRow(
        const JsonPath('when'),
        const Words('Condition'),
        scope: inputs,
      ),
      _cooldown,
      if (_isStep) _at,
      ...ActionKind.rowsOf(value),
    ];
    final Widget body = InnerRows(
      action,
      <RowSpec>[
        ...rows,
        ...otherKeys(action, <String>{
          'type',
          for (final RowSpec row in rows)
            for (final JsonPath path in row.paths)
              if (!path.isDocument) '${path.steps.first}',
        }, advanced: ActionKind.of(type)?.rows != null),
      ],
      owner: rows.first,
      depth: depth,
    );
    if (type != 'navigate' || isLast) return body;
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        WorkNotices(<WorkNotice>[
          WorkNotice(
            id: 'last-${action.root.text}',
            tone: WorkTone.warning,
            text: navigationIsLast,
          ),
        ]),
        body,
      ],
    );
  }
}

/// What an action does. The settings of the old type come back with it.
final class ActionTypeRow extends RowSpec {
  const ActionTypeRow({required this.calls})
    : super(JsonPath.document, const Words('Type'));

  final bool calls;

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) {
    final Map<String, Object?> value =
        context.value(path)! as Map<String, Object?>;
    final String type = '${value['type'] ?? ''}';
    final ActionKind? kind = ActionKind.of(type);
    return PropertyRow(
      context,
      this,
      (RowEdit edit) => TypeSelect<String>(
        id: edit.id,
        label: edit.label,
        value: kind?.type,
        unknown: type.isEmpty ? huiText('Action') : type,
        locked: edit.locked,
        options: <(String, Words)>[
          for (final ActionKind one in ActionKind.plain)
            if (calls || one.type != 'call' || type == 'call')
              (one.type, one.label),
          if (context.advanced || (kind?.flow ?? false))
            for (final ActionKind one in ActionKind.flows)
              (one.type, one.label),
          if (kind != null && kind.rows == null) (kind.type, kind.label),
        ],
        onChosen: (String next) {
          KeptValues.keep(context, type, value);
          edit.refuse(edit.write(_as(context, next, value)));
        },
      ),
    );
  }

  static Map<String, Object?> _as(
    PropertyContext context,
    String type,
    Map<String, Object?> old,
  ) {
    final Object? kept = KeptValues.of(context, type);
    return <String, Object?>{
      ...kept is Map<String, Object?>
          ? kept
          : createDefaultAction(type).toJson(),
      for (final String key in ActionKind.shared)
        if (old.containsKey(key)) key: old[key],
    };
  }
}
