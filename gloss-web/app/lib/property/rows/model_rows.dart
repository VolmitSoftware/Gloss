import '../../logic/json_schema.dart';
import '../json_path.dart';
import '../specs.dart';
import 'plain_rows.dart';

/// The rows of the keys of [shape], which stands at [at] in the part.
List<RowSpec> modelRows(GlossJsonObject shape, JsonPath at, {int depth = 0}) =>
    <RowSpec>[
      for (final GlossJsonField field in _fieldsOf(shape))
        modelRow(field, at.key(field.key), depth: depth),
    ];

Iterable<GlossJsonField> _fieldsOf(GlossJsonObject shape) sync* {
  final Set<String> seen = <String>{};
  for (final GlossJsonField field in shape.fields) {
    if (!field.legacy &&
        _own.contains(field.key) == false &&
        seen.add(field.key)) {
      yield field;
    }
  }
}

/// Keys that the editor keeps itself.
const Set<String> _own = <String>{'schemaVersion', 'revision'};

RowSpec modelRow(GlossJsonField field, JsonPath path, {int depth = 0}) {
  final Words label = Words(field.title);
  if (field.values.isNotEmpty) {
    return field.type == GlossJsonType.boolean
        ? SwitchRow(path, label)
        : ChoiceRow(path, label);
  }
  switch (field.type) {
    case GlossJsonType.boolean:
      return SwitchRow(path, label);
    case GlossJsonType.integer:
      return NumberRow(path, label, rule: const NumberRule(whole: true));
    case GlossJsonType.number:
      return NumberRow(path, label);
    case GlossJsonType.string:
      return TextRow(path, label);
    case GlossJsonType.array:
      if (field.node case final GlossJsonArray list) {
        if (list.fixedLength == 3 &&
            (list.itemType == GlossJsonType.number ||
                list.itemType == GlossJsonType.integer)) {
          return VectorRow(path, label);
        }
        if (list.itemValues.isNotEmpty) return ChipsRow(path, label);
      }
      return RawRow(path, label);
    case GlossJsonType.object:
      if (field.node case final GlossJsonObject shape
          when shape.openKeyType == null &&
              shape.discriminator == null &&
              _fieldsOf(shape).isNotEmpty &&
              depth < 2) {
        return GroupRow(path, label, modelRows(shape, path, depth: depth + 1));
      }
      return RawRow(path, label);
    case GlossJsonType.any:
      return RawRow(path, label);
  }
}
