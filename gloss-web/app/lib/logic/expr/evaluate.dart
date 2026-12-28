part of '../preview_expr.dart';

// ---------------------------------------------------------------------------
// Evaluator
// ---------------------------------------------------------------------------

Object evalPreviewExpr(PExpr expr, PExprScope scope) {
  switch (expr) {
    case PNum(value: final double value):
      return value;
    case PStr(value: final String value):
      return value;
    case PBool(value: final bool value):
      return value;
    case PList(items: final List<PExpr> items):
      return <Object?>[
        for (final PExpr item in items) evalPreviewExpr(item, scope),
      ];
    case PVar(name: final String name):
      final Object? value = scope.variable(name);
      if (value == null) {
        throw PExprException(
          'unknown variable: {name}',
          previewNoPosition,
          <String, Object?>{'name': name},
        );
      }
      return value;
    case PUnary():
      return _evalUnary(expr, scope);
    case PBinary():
      return _evalBinary(expr, scope);
    case PTernary():
      return previewRequireBool(evalPreviewExpr(expr.condition, scope))
          ? evalPreviewExpr(expr.ifTrue, scope)
          : evalPreviewExpr(expr.ifFalse, scope);
    case PCall(name: final String name, args: final List<PExpr> args):
      final List<Object?> values = <Object?>[
        for (final PExpr arg in args) evalPreviewExpr(arg, scope),
      ];
      final Object? result = scope.call(name, values);
      if (result == null) {
        throw PExprException(
          'unknown function: {name}',
          previewNoPosition,
          <String, Object?>{'name': name},
        );
      }
      return result;
  }
}

double evalNumber(PExpr expr, PExprScope scope) =>
    previewRequireNumber(evalPreviewExpr(expr, scope));

bool evalBool(PExpr expr, PExprScope scope) =>
    previewRequireBool(evalPreviewExpr(expr, scope));

/// Numbers render per the integral-string rule: `54.0` becomes `"54"`.
String evalString(PExpr expr, PExprScope scope) =>
    previewStringify(evalPreviewExpr(expr, scope));

/// True when [expr] contains no [PVar] or [PCall] node anywhere — a field the
/// document loader can fold once at build instead of re-evaluating.
bool isConstantExpr(PExpr expr) {
  switch (expr) {
    case PNum():
    case PStr():
    case PBool():
      return true;
    case PList(items: final List<PExpr> items):
      return items.every(isConstantExpr);
    case PVar():
    case PCall():
      return false;
    case PUnary():
      return isConstantExpr(expr.operand);
    case PBinary():
      return isConstantExpr(expr.left) && isConstantExpr(expr.right);
    case PTernary():
      return isConstantExpr(expr.condition) &&
          isConstantExpr(expr.ifTrue) &&
          isConstantExpr(expr.ifFalse);
  }
}

Object _evalUnary(PUnary u, PExprScope scope) {
  final Object value = evalPreviewExpr(u.operand, scope);
  switch (u.op) {
    case '-':
      return -previewRequireNumber(value);
    case '!':
      return !previewRequireBool(value);
    default:
      throw PExprException(
        'unknown unary operator: {operator}',
        previewNoPosition,
        <String, Object?>{'operator': u.op},
      );
  }
}

Object _evalBinary(PBinary b, PExprScope scope) {
  final String op = b.op;
  // && and || short-circuit: the right operand is only evaluated (and its
  // variables/calls only looked up) when the left does not decide the result.
  if (op == '&&') {
    final bool left = previewRequireBool(evalPreviewExpr(b.left, scope));
    return left && previewRequireBool(evalPreviewExpr(b.right, scope));
  }
  if (op == '||') {
    final bool left = previewRequireBool(evalPreviewExpr(b.left, scope));
    return left || previewRequireBool(evalPreviewExpr(b.right, scope));
  }

  final Object left = evalPreviewExpr(b.left, scope);
  final Object right = evalPreviewExpr(b.right, scope);
  switch (op) {
    case '+':
      // Numeric addition unless either side is a string, then concatenation.
      if (left is String || right is String) {
        return previewStringify(left) + previewStringify(right);
      }
      return previewRequireNumber(left) + previewRequireNumber(right);
    case '-':
      return previewRequireNumber(left) - previewRequireNumber(right);
    case '*':
      return previewRequireNumber(left) * previewRequireNumber(right);
    case '/':
      return previewRequireNumber(left) / _requireNonZero(right);
    case '%':
      // Java's truncating remainder keeps the sign of the left operand, which
      // is Dart's remainder(); Dart's own % is the floor variant `mod()` uses.
      return previewRequireNumber(left).remainder(_requireNonZero(right));
    case '==':
      return _valuesEqual(left, right);
    case '!=':
      return !_valuesEqual(left, right);
    case '<':
      return previewRequireNumber(left) < previewRequireNumber(right);
    case '<=':
      return previewRequireNumber(left) <= previewRequireNumber(right);
    case '>':
      return previewRequireNumber(left) > previewRequireNumber(right);
    case '>=':
      return previewRequireNumber(left) >= previewRequireNumber(right);
    default:
      throw PExprException(
        'unknown binary operator: {operator}',
        previewNoPosition,
        <String, Object?>{'operator': op},
      );
  }
}

/// `==`/`!=` compare numbers, strings or booleans; mixed types are an error.
bool _valuesEqual(Object? left, Object? right) {
  if (left is double && right is double) {
    return left == right;
  }
  if (left is String && right is String) {
    return left == right;
  }
  if (left is bool && right is bool) {
    return left == right;
  }
  throw PExprException(
    'cannot compare {leftType} and {rightType}',
    previewNoPosition,
    <String, Object?>{
      'leftType': previewTypeName(left),
      'rightType': previewTypeName(right),
    },
  );
}

// ---------------------------------------------------------------------------
// Coercion helpers, shared with the function library
// ---------------------------------------------------------------------------

double previewRequireNumber(Object? value) {
  if (value is double) {
    return value;
  }
  throw PExprException(
    'expected number, got {type}',
    previewNoPosition,
    <String, Object?>{'type': previewTypeName(value)},
  );
}

bool previewRequireBool(Object? value) {
  if (value is bool) {
    return value;
  }
  throw PExprException(
    'expected boolean, got {type}',
    previewNoPosition,
    <String, Object?>{'type': previewTypeName(value)},
  );
}

double _requireNonZero(Object? value) {
  final double d = previewRequireNumber(value);
  if (d == 0.0) {
    throw const PExprException('division by zero', previewNoPosition);
  }
  return d;
}

String previewTypeName(Object? value) {
  if (value == null) {
    return huiText('null');
  }
  if (value is double) {
    return huiText('number');
  }
  if (value is String) {
    return huiText('string');
  }
  if (value is bool) {
    return huiText('boolean');
  }
  if (value is List) {
    return huiText('list');
  }
  return value.runtimeType.toString();
}

/// Text form of a runtime value. Numbers follow the integral-string rule (a
/// finite double equal to its own rint renders as a `long`, no decimal point);
/// everything else follows Java's `Double.toString`.
String previewStringify(Object? value) {
  if (value is String) {
    return value;
  }
  if (value is double) {
    return _numberToString(value);
  }
  if (value is bool) {
    return value ? 'true' : 'false';
  }
  throw PExprException(
    'cannot convert {type} to string',
    previewNoPosition,
    <String, Object?>{'type': previewTypeName(value)},
  );
}

String _numberToString(double value) {
  if (value.isFinite && value == value.roundToDouble()) {
    return previewLongToString(value);
  }
  return _javaDoubleToString(value);
}

/// Java `Long.toString((long) value)` for an integral double, saturating cast
/// included: `(long) 1e21` is `Long.MAX_VALUE`, not `1e21`.
String previewLongToString(double value) {
  if (value >= _longMaxAsDouble) {
    return '9223372036854775807';
  }
  if (value <= _longMinAsDouble) {
    return '-9223372036854775808';
  }
  // Exact on both the VM (64-bit ints) and the web (BigInt) above 2^53.
  return value.abs() < 9007199254740992.0
      ? value.toInt().toString()
      : BigInt.from(value).toString();
}

/// Java `Double.toString`: plain decimal in `[1e-3, 1e7)`, scientific notation
/// outside it, always with at least one fraction digit. Dart prints plain
/// decimals over a much wider range and writes exponents as `e+7`.
String _javaDoubleToString(double value) {
  if (value.isNaN) {
    return 'NaN';
  }
  if (value.isInfinite) {
    return value.isNegative ? '-Infinity' : 'Infinity';
  }
  final double magnitude = value.abs();
  if (magnitude >= 1e-3 && magnitude < 1e7) {
    return value.toString();
  }
  if (magnitude == 0.0) {
    return value.isNegative ? '-0.0' : '0.0';
  }
  final String exponential = value.toStringAsExponential();
  final int marker = exponential.indexOf('e');
  String mantissa = exponential.substring(0, marker);
  if (!mantissa.contains('.')) {
    mantissa = '$mantissa.0';
  }
  String exponent = exponential.substring(marker + 1);
  if (exponent.startsWith('+')) {
    exponent = exponent.substring(1);
  }
  return '${mantissa}E$exponent';
}

/// Java `Math.round` as a double: ties go toward positive infinity, so
/// `round(2.5)` is `3` and `round(-2.5)` is `-2`. Dart's [num.round] rounds
/// ties away from zero, which disagrees on every negative half.
double previewRound(double value) {
  if (value.isNaN) {
    return 0.0;
  }
  if (value >= _longMaxAsDouble) {
    return _longMaxAsDouble;
  }
  if (value <= _longMinAsDouble) {
    return _longMinAsDouble;
  }
  final double floor = value.floorToDouble();
  // `value - floor` is exact here, so 0.49999999999999994 stays below the tie
  // instead of being lifted over it by a `floor(value + 0.5)` shortcut.
  final double rounded = value - floor >= 0.5 ? floor + 1.0 : floor;
  // Java's result comes back through a long, which has no negative zero.
  return rounded == 0.0 ? 0.0 : rounded;
}

/// The unsigned low 32 bits of Java's `(long) value` cast — the narrowing every
/// colour goes through before its channels are read.
int previewNarrowArgb(double value) {
  if (value.isNaN) {
    return 0;
  }
  final double truncated = value.truncateToDouble();
  if (truncated >= _longMaxAsDouble) {
    return 0xFFFFFFFF;
  }
  if (truncated <= _longMinAsDouble) {
    return 0;
  }
  // Dart's % is the floor variant, so a negative value lands on its
  // two's-complement image without a sign fixup.
  return (truncated % 4294967296.0).toInt();
}

/// `(double) Long.MAX_VALUE` and `(double) Long.MIN_VALUE`, the two saturation
/// points of Java's double-to-long cast.
const double _longMaxAsDouble = 9223372036854775807.0;
const double _longMinAsDouble = -9223372036854775808.0;
