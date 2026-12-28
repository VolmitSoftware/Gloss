/// What a key means: the title, the text and the source that the help of
/// Properties has for it, so that both say the same.
library;

import '../config/field_docs.dart';
import '../l10n/hui_localizations.dart';
import '../logic/json_schema.dart';
import 'json_caret.dart';

/// What one key explains, ready to render.
final class HuiCodeKeyDoc {
  const HuiCodeKeyDoc({
    required this.start,
    required this.path,
    required this.title,
    required this.body,
    required this.detail,
    this.citation,
  });

  /// Where the key stands in the text.
  final int start;

  /// `$.components[0].data.icon.style.billboard`, the spelling `HuiIssue`
  /// uses, so a hover and a validation row name the same node the same way.
  final String path;

  final String title;
  final String body;

  /// Type, default and accepted values, on one line. Empty when the model has
  /// nothing to add beyond the body.
  final String detail;

  /// The Gloss source line or schema pointer the body is read from.
  final String? citation;
}

/// How many accepted values a hover card prints before it gives up and counts
/// the rest. The entity icon accepts ninety-odd keys; a tooltip is not a list.
const int huiCodeHoverValueLimit = 6;

/// The explanation for the key token covering [offset], or null when nothing
/// there is a key.
///
/// A key the model does not know is not an error and does not return null: the
/// models preserve unknown keys through `extras`, so the card says so instead
/// of pretending the key is a mistake.
HuiCodeKeyDoc? huiCodeKeyDoc({
  required GlossJsonObject root,
  required String source,
  required int offset,
}) {
  final JsonKeyHit? hit = jsonKeyAt(source, offset);
  if (hit == null) return null;
  final String path = glossJsonPathText(hit.path);
  final GlossJsonField? field = glossJsonFieldAt(root, hit.path);
  if (field == null) {
    final GlossJsonNode? container = glossJsonNodeAt(
      root,
      hit.path.sublist(0, hit.path.length - 1),
    );
    final String? openSummary = container is GlossJsonObject
        ? container.openKeySummary
        : null;
    final String body = openSummary == null
        ? huiText(
            'Gloss does not read a key by this name here. The editor keeps it '
            'through every round trip rather than dropping it, so a key a '
            'newer plugin build writes survives being edited.',
          )
        : huiText(openSummary);
    return HuiCodeKeyDoc(
      start: hit.start,
      path: path,
      title: hit.key,
      body: body,
      detail: '',
    );
  }
  final HuiFieldDoc? doc = field.docKey == null
      ? null
      : huiFieldDoc(field.docKey!);
  return HuiCodeKeyDoc(
    start: hit.start,
    path: path,
    title: doc?.title ?? huiText(field.title),
    body: doc?.body ?? huiText(field.summary),
    detail: huiCodeFieldDetail(field),
    citation: doc?.citation,
  );
}

/// `boolean · default true` / `string · one of ascend, descend, …`.
String huiCodeFieldDetail(GlossJsonField field) {
  final List<String> parts = <String>[huiText(field.type.label)];
  if (field.defaultLiteral != null) {
    parts.add(
      huiText('default {value}', <String, Object?>{
        'value': field.defaultLiteral,
      }),
    );
  }
  if (field.values.isNotEmpty) {
    final List<String> shown = <String>[
      for (final GlossJsonValue value in field.values.take(
        huiCodeHoverValueLimit,
      ))
        value.literal,
    ];
    final int rest = field.values.length - shown.length;
    parts.add(
      rest > 0
          ? huiText('one of {values}, and {count} more', <String, Object?>{
              'values': shown.join(', '),
              'count': rest,
            })
          : huiText('one of {values}', <String, Object?>{
              'values': shown.join(', '),
            }),
    );
  }
  return parts.join(' · ');
}
