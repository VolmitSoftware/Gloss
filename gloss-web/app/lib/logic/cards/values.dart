part of '../preview_card_scene.dart';

// ---------------------------------------------------------------------------
// Field evaluation
// ---------------------------------------------------------------------------

/// Parsed expression sources, keyed by source text. Parsing is pure, the scene
/// rebuilds on every simulation tick, and a document's field sources are a
/// small fixed set, so re-lexing them twenty times a second is pure waste. The
/// cache is cleared wholesale once it outgrows [_exprCacheLimit], which bounds
/// it while an author is typing new sources into a field.
const int _exprCacheLimit = 512;

final Map<String, PExpr> _exprCache = <String, PExpr>{};
final Map<String, PExpr> _particleExprCache = <String, PExpr>{};

PExpr _compile(String source) {
  final PExpr? cached = _exprCache[source];
  if (cached != null) return cached;
  final PExpr parsed = parsePreviewExpr(source);
  if (_exprCache.length >= _exprCacheLimit) _exprCache.clear();
  _exprCache[source] = parsed;
  return parsed;
}

PExpr _compileParticleText(String source) {
  final PExpr? cached = _particleExprCache[source];
  if (cached != null) return cached;
  final PExpr parsed = _markParticleTextLiterals(_compile(source));
  if (_particleExprCache.length >= _exprCacheLimit) {
    _particleExprCache.clear();
  }
  _particleExprCache[source] = parsed;
  return parsed;
}

PExpr _markParticleTextLiterals(PExpr expression) {
  return switch (expression) {
    PNum() => expression,
    PStr(value: final String value) => PStr(
      parseGlossParticleText(value).marked,
    ),
    PBool() => expression,
    PList(items: final List<PExpr> items) => PList(<PExpr>[
      for (final PExpr item in items) _markParticleTextLiterals(item),
    ]),
    PVar() => expression,
    PUnary(op: final String op, operand: final PExpr operand) => PUnary(
      op,
      _markParticleTextLiterals(operand),
    ),
    PBinary(
      op: final String op,
      left: final PExpr left,
      right: final PExpr right,
    ) =>
      PBinary(
        op,
        _markParticleTextLiterals(left),
        _markParticleTextLiterals(right),
      ),
    PTernary(
      condition: final PExpr condition,
      ifTrue: final PExpr ifTrue,
      ifFalse: final PExpr ifFalse,
    ) =>
      PTernary(
        _markParticleTextLiterals(condition),
        _markParticleTextLiterals(ifTrue),
        _markParticleTextLiterals(ifFalse),
      ),
    PCall(name: final String name, args: final List<PExpr> args) => PCall(
      name,
      <PExpr>[
        for (final PExpr argument in args) _markParticleTextLiterals(argument),
      ],
    ),
  };
}

/// A number-or-expression field.
///
/// [HuiRawExpr] is `Object?` and the model is MUTABLE: the JSON decoder only
/// ever stores a `num`, a `String` or a `bool`, but editor UI code assigns to
/// these fields directly and can put anything in one. A wrong primitive is
/// therefore a first-class case here, reported with the parser's own wording
/// rather than left to become a `TypeError` out of a cast.
double _number(Object? raw, double fallback, PExprScope scope, String field) {
  if (raw == null) return fallback;
  if (raw is num) return raw.toDouble();
  if (raw is! String) {
    throw PExprException(
      '{field}: must be a number or a string expression',
      previewNoPosition,
      <String, Object?>{'field': field},
    );
  }
  return _labelled(field, () => evalNumber(_compile(raw), scope));
}

/// Positions and sizes round; `Math.round` is half-UP, not half-away-from-zero,
/// which is what [previewRound] reproduces.
int _coordinate(Object? raw, double fallback, PExprScope scope, String field) =>
    previewRound(_number(raw, fallback, scope, field)).toInt();

/// Reinterprets the unsigned ARGB double the expression language carries
/// colours as; see [previewNarrowArgb].
int _color(Object? raw, double fallback, PExprScope scope, String field) =>
    previewNarrowArgb(_number(raw, fallback, scope, field));

/// A boolean-or-expression field; see [_number] on why a wrong primitive is a
/// reported case rather than a cast failure.
bool _bool(Object? raw, bool fallback, PExprScope scope, String field) {
  if (raw == null) return fallback;
  if (raw is bool) return raw;
  if (raw is! String) {
    throw PExprException(
      '{field}: must be a boolean or a string expression',
      previewNoPosition,
      <String, Object?>{'field': field},
    );
  }
  return _labelled(field, () => evalBool(_compile(raw), scope));
}

String _string(Object? raw, PExprScope scope, String field) {
  if (raw is! String) {
    throw PExprException(
      '{field}: must be a string expression',
      previewNoPosition,
      <String, Object?>{'field': field},
    );
  }
  return _labelled(field, () => evalString(_compile(raw), scope));
}

/// Names the field a failure came from. The plugin reports the compiled path
/// (`elements[3].width`) because its failures happen at load; the editor
/// resolves fields on every build, so the field name is what a message can
/// carry without re-deriving the element's index.
T _labelled<T>(String field, T Function() body) {
  try {
    return body();
  } on PExprException catch (failure) {
    throw PExprException(
      '{field}: {message}',
      failure.position,
      <String, Object?>{
        'field': field,
        'message': failure.localizedMessageArgument,
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Expansion budget and scope
// ---------------------------------------------------------------------------

/// How many more elements one build may expand. Counts attempts rather than
/// emitted elements, so a document whose elements are all invisible still costs
/// a bounded amount of work.
class _Budget {
  _Budget(this.remaining);

  int remaining;

  bool get exhausted => remaining <= 0;

  void take() => remaining--;
}

/// Resolves one repeat variable, delegating everything else to the simulation.
class _RepeatScope implements PExprScope {
  const _RepeatScope(this.parent, this.name, this.value);

  final PExprScope parent;
  final String name;
  final Object value;

  @override
  Object? variable(String dottedName) =>
      name == dottedName ? value : parent.variable(dottedName);

  @override
  Object? call(String function, List<Object?> args) =>
      parent.call(function, args);
}

int _cardArgb(String? value, int fallback) =>
    value == null || !RegExp(r'^#[a-fA-F0-9]{8}$').hasMatch(value)
    ? fallback
    : int.parse(value.substring(1), radix: 16);
