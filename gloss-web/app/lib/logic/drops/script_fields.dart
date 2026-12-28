part of '../real_drop_script.dart';

/// Which axis object a field name belongs to, and its neutral source.
final class _AxisField {
  const _AxisField(this.field, this.of);

  final String field;
  final GlossRealDropScriptAxis Function(GlossRealDropScript script) of;
}

const List<_AxisField> _axisFields = <_AxisField>[
  _AxisField('script.offset', _offsetOf),
  _AxisField('script.rotation', _rotationOf),
  _AxisField('script.scale', _scaleOf),
];

GlossRealDropScriptAxis _offsetOf(GlossRealDropScript script) => script.offset;
GlossRealDropScriptAxis _rotationOf(GlossRealDropScript script) =>
    script.rotation;
GlossRealDropScriptAxis _scaleOf(GlossRealDropScript script) => script.scale;

const List<String> _numericFields = <String>[
  'script.offset.x',
  'script.offset.y',
  'script.offset.z',
  'script.rotation.x',
  'script.rotation.y',
  'script.rotation.z',
  'script.scale.x',
  'script.scale.y',
  'script.scale.z',
];

/// Parses, length-checks and name-checks one expression source.
///
/// Returns null when it did not compile, having already recorded why. The
/// unknown-variable and unknown-function walk is the server's `validateTree`:
/// a name is legal only if it is a built-in or a `vars` entry declared *before*
/// this one, which is what makes forward references an error rather than a
/// silent zero.
PExpr? _compile(
  String field,
  String path,
  String source,
  Set<String> declared,
  Set<String> referenced,
  List<RealDropScriptIssue> issues,
) {
  if (source.trim().isEmpty) {
    _add(
      issues,
      path,
      '{field} must be a non-blank expression',
      <String, Object?>{'field': field},
    );
    return null;
  }
  if (source.length > GlossRealDropScript.maxSourceLength) {
    _add(issues, path, '{field} exceeds {limit} characters', <String, Object?>{
      'field': field,
      'limit': GlossRealDropScript.maxSourceLength,
    });
    return null;
  }
  final PExpr expression;
  try {
    expression = parsePreviewExpr(source);
  } on PExprException catch (e) {
    _add(
      issues,
      path,
      e.position == previewNoPosition
          ? '{field}: {message}'
          : '{field}: {message} at position {position}',
      <String, Object?>{
        'field': field,
        'message': _DeferredText(() => e.message),
        if (e.position != previewNoPosition) 'position': e.position,
      },
    );
    return null;
  }
  final int before = issues.length;
  _walk(field, path, source, expression, declared, referenced, issues);
  return issues.length == before ? expression : null;
}

void _walk(
  String field,
  String path,
  String source,
  PExpr expression,
  Set<String> declared,
  Set<String> referenced,
  List<RealDropScriptIssue> issues,
) {
  switch (expression) {
    case PNum():
    case PStr():
    case PBool():
      return;
    case PVar(name: final String name):
      if (!realDropScriptVariables.contains(name) && !declared.contains(name)) {
        _add(
          issues,
          path,
          "{field}: unknown variable '{name}' at position {position}",
          <String, Object?>{
            'field': field,
            'name': name,
            'position': math.max(0, source.indexOf(name)),
          },
        );
        return;
      }
      referenced.add(name);
    case PList(items: final List<PExpr> items):
      for (final PExpr item in items) {
        _walk(field, path, source, item, declared, referenced, issues);
      }
    case PUnary():
      _walk(
        field,
        path,
        source,
        expression.operand,
        declared,
        referenced,
        issues,
      );
    case PBinary():
      _walk(field, path, source, expression.left, declared, referenced, issues);
      _walk(
        field,
        path,
        source,
        expression.right,
        declared,
        referenced,
        issues,
      );
    case PTernary():
      _walk(
        field,
        path,
        source,
        expression.condition,
        declared,
        referenced,
        issues,
      );
      _walk(
        field,
        path,
        source,
        expression.ifTrue,
        declared,
        referenced,
        issues,
      );
      _walk(
        field,
        path,
        source,
        expression.ifFalse,
        declared,
        referenced,
        issues,
      );
    case PCall(name: final String name, args: final List<PExpr> args):
      if (!realDropScriptFunctions.contains(name) &&
          !previewStandardFunctionNames.contains(name)) {
        _add(
          issues,
          path,
          "{field}: unknown function '{name}' at position {position}",
          <String, Object?>{
            'field': field,
            'name': name,
            'position': math.max(0, source.indexOf(name)),
          },
        );
        return;
      }
      for (final PExpr argument in args) {
        _walk(field, path, source, argument, declared, referenced, issues);
      }
  }
}

void _add(
  List<RealDropScriptIssue> issues,
  String path,
  String message, [
  Map<String, Object?> messageArguments = const <String, Object?>{},
]) {
  // One message per field is what the server prints, because it refuses the
  // document at the first one. Repeating the same complaint four times over
  // the four sample contexts would only pad the validation panel.
  if (issues.any(
    (RealDropScriptIssue issue) =>
        issue.path == path &&
        issue.englishMessage == message &&
        issue.message == huiText(message, messageArguments),
  )) {
    return;
  }
  issues.add(
    RealDropScriptIssue(
      path: path,
      message: message,
      messageArguments: messageArguments,
    ),
  );
}

/// `RealDropScriptPlan.color`: a number is an ARGB value narrowed the way
/// Java's `(int) (long)` cast narrows it; a string must be `#RRGGBB` or
/// `#AARRGGBB`, and an empty one means no glow.
int _colorOf(Object? result) {
  if (result is double) {
    return result.isFinite ? previewNarrowArgb(result) : 0;
  }
  if (result is String) {
    final String text = result.trim();
    if (text.isEmpty) return 0;
    final String digits = text.startsWith('#') ? text.substring(1) : text;
    final int? value = digits.length == 6 || digits.length == 8
        ? int.tryParse(digits, radix: 16)
        : null;
    if (value == null) {
      throw PExprException(
        "script.glow string must be #RRGGBB or #AARRGGBB, got '{text}'",
        previewNoPosition,
        <String, Object?>{'text': text},
      );
    }
    return digits.length == 6 ? value | 0xFF000000 : value;
  }
  throw PExprException(
    'script.glow must evaluate to a color number or a #RRGGBB string, '
    'got {type}',
    previewNoPosition,
    <String, Object?>{'type': _DeferredText(() => previewTypeName(result))},
  );
}

/// The drop scope: built-ins first from the context, `vars` shadowing nothing
/// but resolved ahead of them because a name that shadows a built-in is
/// refused at compile time.
final class _Scope implements PExprScope {
  _Scope(this.context);

  final RealDropScriptContext context;
  final Map<String, Object> locals = <String, Object>{};

  @override
  Object? variable(String dottedName) {
    final Object? local = locals[dottedName];
    if (local != null) return local;
    return switch (dottedName) {
      't' => context.t,
      'age' => context.age.toDouble(),
      'index' => context.index.toDouble(),
      'count' => context.count.toDouble(),
      'amount' => context.amount.toDouble(),
      'onGround' => context.onGround,
      'settled' => context.settled,
      'phase' => context.phase,
      'stateTime' => context.stateTime,
      'impactSpeed' => context.impactSpeed,
      'inWater' => context.inWater,
      'inLava' => context.inLava,
      'bounces' => context.bounces.toDouble(),
      'velocityX' => context.velocityX,
      'velocityY' => context.velocityY,
      'velocityZ' => context.velocityZ,
      'speed' => context.speed,
      'height' => context.height,
      'blockLight' => context.blockLight.toDouble(),
      'skyLight' => context.skyLight.toDouble(),
      'random' => context.random,
      'material' => context.material,
      'isBlock' => context.kind == DropModelKind.block,
      'isFlat' => context.kind == DropModelKind.flat,
      'isThin' => context.kind == DropModelKind.thin,
      'pi' => math.pi,
      _ => null,
    };
  }

  @override
  Object? call(String name, List<Object?> args) {
    switch (name) {
      case 'materialIs':
        return realDropNormalizeMaterial(_stringArgument(name, args)) ==
            context.material;
      case 'materialMatches':
        return realDropGlobPattern(
          realDropNormalizeMaterial(_stringArgument(name, args)),
        ).hasMatch(context.material);
      default:
        return previewStdFunction(name, args);
    }
  }

  static String _stringArgument(String name, List<Object?> args) {
    if (args.length != 1) {
      throw PExprException(
        '{name} expects exactly one argument, got {count}',
        previewNoPosition,
        <String, Object?>{'name': name, 'count': args.length},
      );
    }
    final Object? value = args.first;
    if (value is String) return value;
    throw PExprException(
      '{name} argument 1 must be a string',
      previewNoPosition,
      <String, Object?>{'name': name},
    );
  }
}

/// `RealDropScriptPlan.normalizeMaterial`: strip a namespace, upper case, and
/// fold spaces and hyphens to underscores, so `materialIs('minecraft:soul
/// torch')` and `materialIs('SOUL_TORCH')` are the same test.
String realDropNormalizeMaterial(String value) {
  final String trimmed = value.trim();
  final int colon = trimmed.indexOf(':');
  final String bare = colon < 0 ? trimmed : trimmed.substring(colon + 1);
  return bare.toUpperCase().replaceAll(' ', '_').replaceAll('-', '_');
}

final Map<String, RegExp> _patterns = <String, RegExp>{};

/// `RealDropScriptPlan.globPattern`: `*` is any run, `?` is exactly one, and
/// everything else is literal. Anchored, because Java's `Matcher.matches`
/// requires the whole name to match.
RegExp realDropGlobPattern(String glob) => _patterns.putIfAbsent(glob, () {
  final StringBuffer regex = StringBuffer('^');
  for (int index = 0; index < glob.length; index++) {
    final String symbol = glob[index];
    if (symbol == '*') {
      regex.write('.*');
      continue;
    }
    if (symbol == '?') {
      regex.write('.');
      continue;
    }
    regex.write(RegExp.escape(symbol));
  }
  regex.write(r'$');
  return RegExp(regex.toString());
});
