import '../preview_expr.dart';

/// One value of the sample that a condition asks for.
sealed class ViewerChange {
  const ViewerChange();
}

final class ViewerPermission extends ViewerChange {
  const ViewerPermission(this.name, {required this.has});

  final String name;
  final bool has;
}

final class ViewerGroup extends ViewerChange {
  const ViewerGroup(this.name, {required this.has});

  final String name;
  final bool has;
}

/// A variable by its full name, such as `viewer.level`.
final class ViewerValue extends ViewerChange {
  const ViewerValue(this.name, this.value);

  final String name;

  /// A double, a String or a bool.
  final Object value;
}

/// What has to become true about the viewer so that [condition] answers
/// [wanted]. Null when that does not follow from its shape alone: the caller
/// tries the answer and offers it only when it works.
List<ViewerChange>? changesFor(
  PExpr condition, {
  bool wanted = true,
}) => switch (condition) {
  PBool(:final bool value) => value == wanted ? const <ViewerChange>[] : null,
  PUnary(op: '!', :final PExpr operand) => changesFor(operand, wanted: !wanted),
  PBinary(op: '&&', :final PExpr left, :final PExpr right) =>
    wanted ? _both(left, right, true) : _either(left, right, false),
  PBinary(op: '||', :final PExpr left, :final PExpr right) =>
    wanted ? _either(left, right, true) : _both(left, right, false),
  PBinary(:final String op, :final PExpr left, :final PExpr right) => _compared(
    op,
    left,
    right,
    wanted,
  ),
  PVar(:final String name) => <ViewerChange>[ViewerValue(name, wanted)],
  PCall(name: 'hasPermission', args: [_, PStr(:final String value)]) =>
    <ViewerChange>[ViewerPermission(value, has: wanted)],
  PCall(name: 'inGroup', args: [_, PStr(:final String value)]) =>
    <ViewerChange>[ViewerGroup(value, has: wanted)],
  PCall(
    name: 'oneOf',
    args: [
      PVar(:final String name),
      PList(items: [PStr(:final String value), ...]),
    ],
  )
      when wanted =>
    <ViewerChange>[ViewerValue(name, value)],
  PCall(
    name: 'startsWith' || 'contains' || 'endsWith',
    args: [PVar(:final String name), PStr(:final String value)],
  )
      when wanted =>
    <ViewerChange>[ViewerValue(name, value)],
  _ => null,
};

List<ViewerChange>? _both(PExpr left, PExpr right, bool wanted) => switch ((
  changesFor(left, wanted: wanted),
  changesFor(right, wanted: wanted),
)) {
  (final List<ViewerChange> a, final List<ViewerChange> b) => <ViewerChange>[
    ...a,
    ...b,
  ],
  _ => null,
};

List<ViewerChange>? _either(PExpr left, PExpr right, bool wanted) =>
    changesFor(left, wanted: wanted) ?? changesFor(right, wanted: wanted);

const Map<String, String> _turned = <String, String>{
  '<': '>',
  '>': '<',
  '<=': '>=',
  '>=': '<=',
};
const Map<String, String> _denied = <String, String>{
  '==': '!=',
  '!=': '==',
  '<': '>=',
  '>=': '<',
  '>': '<=',
  '<=': '>',
};

List<ViewerChange>? _compared(String op, PExpr left, PExpr right, bool wanted) {
  if (right is PVar && left is! PVar) {
    return _compared(_turned[op] ?? op, right, left, wanted);
  }
  final String? asked = wanted ? op : _denied[op];
  if (asked == null || left is! PVar) return null;
  final Object? value = switch (right) {
    PNum(:final double value) => _beside(asked, value),
    PUnary(op: '-', operand: PNum(:final double value)) => _beside(
      asked,
      -value,
    ),
    PStr(:final String value) when asked == '==' => value,
    PBool(:final bool value) when asked == '==' => value,
    PBool(:final bool value) when asked == '!=' => !value,
    _ => null,
  };
  return value == null ? null : <ViewerChange>[ViewerValue(left.name, value)];
}

/// The nearest whole number on the side that [op] asks for.
double? _beside(String op, double value) => switch (op) {
  '==' || '<=' || '>=' => value,
  '<' => value.ceilToDouble() - 1,
  '>' || '!=' => value.floorToDouble() + 1,
  _ => null,
};
