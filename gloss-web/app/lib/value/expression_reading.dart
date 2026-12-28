import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../logic/preview_doc_validation.dart';
import '../logic/preview_expr.dart';
import '../logic/preview_sim.dart' show previewCategoryVariableNames;
import '../model/preview_doc.dart' show previewShowExpression;
import '../property/property_context.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'expression_words.dart';

/// Follows the sample and says what the expression [raw] comes to.
class SampleReading extends StatelessWidget {
  const SampleReading({
    required this.context,
    required this.raw,
    required this.reading,
    required this.builder,
    super.key,
  });

  final PropertyContext context;
  final Object? raw;

  /// Words for a value, or null for a value that does not belong here.
  final String? Function(Object value) reading;
  final Widget Function(String? note) builder;

  bool get _isCard => context.kind.name == 'containerPreview';

  String? _note() {
    final String? unknown = _isCard ? _missing() : null;
    if (unknown != null) return unknown;
    return switch (sampleValue(context, raw)) {
      null => null,
      final Object value => reading(value),
    };
  }

  /// A name that the block in the simulation does not have.
  String? _missing() {
    final Object? source = previewShowExpression(raw);
    if (source is! String || source.isEmpty) return null;
    final Set<String> has = previewCategoryVariableNames(
      context.workspace.store.previewSim.category,
    ).toSet();
    String? missing;
    try {
      previewCollectVarRefs(parsePreviewExpr(source), (String name) {
        if (previewFlatCatalog.contains(name) && !has.contains(name)) {
          missing ??= name;
        }
      });
    } on PExprException {
      return null;
    }
    return missing == null
        ? null
        : huiText(
            '{name} is not published while previewing this category; it reads as unresolved there.',
            <String, Object?>{'name': missing},
          );
  }

  @override
  Widget build(BuildContext context) => Watch<String?>(
    on: <Listenable>[
      if (_isCard)
        this.context.workspace.store.previewSim
      else
        this.context.session.sample,
    ],
    pick: _note,
    builder: (BuildContext context, String? note) => builder(note),
  );
}

/// The text of a value that may be an expression.
String rawExpression(Object? value) => switch (value) {
  null => '',
  final String text => text,
  final num number => previewStringify(number.toDouble()),
  final bool on => '$on',
  final Object other => jsonEncode(other),
};
