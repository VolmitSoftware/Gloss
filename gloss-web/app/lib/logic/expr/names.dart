part of '../preview_doc_validation.dart';

// ---------------------------------------------------------------------------
// Variable-name checking, shared by [validatePreviewDoc] below and by the
// inspector's inline expression-field warnings.
// ---------------------------------------------------------------------------

/// Every adapter/state variable name any simulated category publishes: the
/// editor's mirror of `PreviewDocumentParser.flatCatalog`, built from
/// [previewSimGroupVariables] (the editor's own port of
/// `PreviewStateAdapters.catalog()`) rather than retyped. A cataloged name is
/// accepted in ANY document regardless of which category it actually gets
/// simulated against — `knownAdapterVariableFromAnyCategoryIsAccepted` in the
/// plugin's parser tests — because a compiled document is not statically
/// bound to one category.
final Set<String> previewFlatCatalog = <String>{
  for (final List<String> group in previewSimGroupVariables.values) ...group,
  ...previewStandardVariableNames,
};

/// Functions available to every compiled preview expression. A chosen
/// autocomplete entry includes `(` so the next keystroke is the first
/// argument, while variable suggestions remain bare identifiers.
const List<String> previewExpressionFunctionNames = <String>[
  'lang',
  'count',
  'occupied',
  'item',
  'itemName',
  'name',
  'papi',
  'papiNumber',
  'metric',
  ...previewStandardFunctionNames,
];

/// Every name a provider namespace may not take: each cataloged variable, the
/// first segment of the dotted ones (`inventory`, `surge`), and `vars`. Port
/// of `PreviewStateAdapters.reservedNamespaces`.
final Set<String> previewReservedNamespaces = <String>{
  'vars',
  for (final String name in previewFlatCatalog) ...<String>[
    name,
    if (name.contains('.')) name.substring(0, name.indexOf('.')),
  ],
};

/// One problem with a single `PVar` reference: either a hard failure the
/// plugin itself refuses to compile, or a soft warning it logs and still
/// compiles ([HuiSeverity.warning] for an unreserved provider namespace).
class PreviewVarProblem {
  const PreviewVarProblem(
    this.severity,
    this.message, [
    this.messageArguments = const <String, Object?>{},
  ]);

  final HuiSeverity severity;
  final String message;
  final Map<String, Object?> messageArguments;
}

/// Port of `PreviewDocumentParser.checkVariableName`. [declaredVars] is every
/// name declared in the document's own `match.vars` plus every variant's
/// `vars` — document-wide, per
/// `varsDeclaredOnAVariantAreAcceptedDocumentWide`. [scope] is the current
/// element's repeat variable name, or empty when the field being checked is
/// outside any repeat (or is the repeat's own `count`, which is evaluated
/// before its variable comes into scope).
PreviewVarProblem? previewCheckVariableName(
  String name, {
  required Set<String> declaredVars,
  Set<String> scope = const <String>{},
}) {
  if (previewFlatCatalog.contains(name)) return null;
  if (name.startsWith('vars.')) {
    if (declaredVars.contains(name.substring('vars.'.length))) return null;
    return PreviewVarProblem(
      HuiSeverity.error,
      'Unknown variable: {name}',
      <String, Object?>{'name': name},
    );
  }
  final int dot = name.indexOf('.');
  if (dot < 0) {
    if (scope.contains(name)) return null;
    return PreviewVarProblem(
      HuiSeverity.error,
      'Unknown variable: {name}',
      <String, Object?>{'name': name},
    );
  }
  final String prefix = name.substring(0, dot);
  if (previewReservedNamespaces.contains(prefix)) {
    return PreviewVarProblem(
      HuiSeverity.error,
      'Unknown variable: {name}',
      <String, Object?>{'name': name},
    );
  }
  return PreviewVarProblem(
    HuiSeverity.warning,
    '{name} references provider namespace "{prefix}", which nothing currently '
    'cataloged publishes. It may be supplied by another plugin at runtime, or '
    'it may be a typo.',
    <String, Object?>{'name': name, 'prefix': prefix},
  );
}

/// Visits every `PVar` name referenced anywhere in [expr] — inside list
/// literals, unary/binary operands, ternary branches and call arguments. A
/// function's own name is never visited: names are never dotted the way a
/// variable is, and the parser never validates a function name statically
/// either (an unknown one is only ever caught by evaluating it).
void previewCollectVarRefs(PExpr expr, void Function(String name) visit) {
  switch (expr) {
    case PVar(name: final String name):
      visit(name);
    case PList(items: final List<PExpr> items):
      for (final PExpr item in items) {
        previewCollectVarRefs(item, visit);
      }
    case PUnary(operand: final PExpr operand):
      previewCollectVarRefs(operand, visit);
    case PBinary(left: final PExpr left, right: final PExpr right):
      previewCollectVarRefs(left, visit);
      previewCollectVarRefs(right, visit);
    case PTernary(
      condition: final PExpr condition,
      ifTrue: final PExpr ifTrue,
      ifFalse: final PExpr ifFalse,
    ):
      previewCollectVarRefs(condition, visit);
      previewCollectVarRefs(ifTrue, visit);
      previewCollectVarRefs(ifFalse, visit);
    case PCall(args: final List<PExpr> args):
      for (final PExpr arg in args) {
        previewCollectVarRefs(arg, visit);
      }
    case PNum():
    case PStr():
    case PBool():
      break;
  }
}

/// Visits every `PStr` literal anywhere in [expr], mirroring
/// [previewCollectVarRefs]'s traversal — used to spot legacy
/// `holoui.preview.*` lang keys passed to `lang()` or concatenated into text.
void _previewCollectStrLiterals(PExpr expr, void Function(String value) visit) {
  switch (expr) {
    case PStr(value: final String value):
      visit(value);
    case PList(items: final List<PExpr> items):
      for (final PExpr item in items) {
        _previewCollectStrLiterals(item, visit);
      }
    case PUnary(operand: final PExpr operand):
      _previewCollectStrLiterals(operand, visit);
    case PBinary(left: final PExpr left, right: final PExpr right):
      _previewCollectStrLiterals(left, visit);
      _previewCollectStrLiterals(right, visit);
    case PTernary(
      condition: final PExpr condition,
      ifTrue: final PExpr ifTrue,
      ifFalse: final PExpr ifFalse,
    ):
      _previewCollectStrLiterals(condition, visit);
      _previewCollectStrLiterals(ifTrue, visit);
      _previewCollectStrLiterals(ifFalse, visit);
    case PCall(args: final List<PExpr> args):
      for (final PExpr arg in args) {
        _previewCollectStrLiterals(arg, visit);
      }
    case PNum():
    case PVar():
    case PBool():
      break;
  }
}

/// True when [expr] contains no `PVar` and no `PCall` anywhere in its tree —
/// the editor's mirror of the plugin's `ExprEvaluator.isConstant`. A call is
/// never folded even with constant arguments: folding runs against an empty
/// scope with no function library wired in, so attempting one would flag
/// every document that uses a pure function like `sin(1)` in an otherwise
/// constant field as broken.
bool previewIsConstantExpr(PExpr expr) {
  switch (expr) {
    case PNum():
    case PStr():
    case PBool():
      return true;
    case PList(items: final List<PExpr> items):
      return items.every(previewIsConstantExpr);
    case PVar():
    case PCall():
      return false;
    case PUnary(operand: final PExpr operand):
      return previewIsConstantExpr(operand);
    case PBinary(left: final PExpr left, right: final PExpr right):
      return previewIsConstantExpr(left) && previewIsConstantExpr(right);
    case PTernary(
      condition: final PExpr condition,
      ifTrue: final PExpr ifTrue,
      ifFalse: final PExpr ifFalse,
    ):
      return previewIsConstantExpr(condition) &&
          previewIsConstantExpr(ifTrue) &&
          previewIsConstantExpr(ifFalse);
  }
}

class _PreviewEmptyScope implements PExprScope {
  const _PreviewEmptyScope();

  @override
  Object? variable(String dottedName) => null;

  @override
  Object? call(String name, List<Object?> args) => null;
}

/// Never actually reached: every expression handed to it has already been
/// proven constant by [previewIsConstantExpr], which is false for any tree
/// containing a `PVar` or `PCall`.
const PExprScope _previewEmptyScope = _PreviewEmptyScope();

/// The constant number [raw] folds to, or null when it is not one: a `num`
/// constant, or a `String` expression that is [previewIsConstantExpr] and
/// evaluates to a `double`. Mirrors `PreviewDocumentParser.fold`/`compileNumericField`
/// restricted to the numeric, already-constant case; a syntax error or a
/// genuinely non-constant expression both fold to null rather than throwing —
/// callers that care about the syntax error see it separately, from parsing
/// the same field for variable references.
double? previewFoldConstantNumber(Object? raw) {
  if (raw is num) return raw.toDouble();
  if (raw is! String) return null;
  final PExpr expr;
  try {
    expr = parsePreviewExpr(raw);
  } on PExprException {
    return null;
  }
  if (!previewIsConstantExpr(expr)) return null;
  try {
    final Object value = evalPreviewExpr(expr, _previewEmptyScope);
    return value is double ? value : null;
  } on PExprException {
    return null;
  }
}

// ---------------------------------------------------------------------------
// Document-level semantic validation
// ---------------------------------------------------------------------------

final Set<String> _previewElementTypeSet = previewElementTypes.toSet();

const Set<String> _previewSpecialValueSet = <String>{
  'enderChest',
  'locked',
  'anyInventoryHolder',
};

final RegExp _previewIdentifierPattern = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$');

/// Cap on a constant `repeat.count`, ported from
/// `PreviewDocumentParser.MAX_REPEAT_COUNT`.
const int previewMaxRepeatCount = 1024;

/// Cap on the compiled element total after expanding every repeat, ported
/// from `PreviewDocumentParser.MAX_TOTAL_TEMPLATES`.
const int previewMaxTotalTemplates = 4096;

/// Every name reachable as `vars.<name>` anywhere in [doc]: the document's own
/// `match.vars` plus every variant's `vars`, document-wide (a variant's own
/// vars are readable from any field, not just that variant's own match — see
/// `varsDeclaredOnAVariantAreAcceptedDocumentWide`). Shared by
/// [validatePreviewDoc] and the inspector's autocomplete list, so the two can
/// never disagree on what `vars.` offers.
Set<String> previewDeclaredVars(HuiPreviewDoc doc) => <String>{
  ...doc.match.vars.keys,
  for (final HuiPreviewVariant variant in doc.variants) ...variant.vars.keys,
};
