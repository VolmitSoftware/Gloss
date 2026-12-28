import '../logic/document_presets.dart';
import '../logic/json_schema.dart';

const GlossJsonObject _anyValues = GlossJsonObject(
  openKeyType: GlossJsonType.any,
);

/// The presets hold values of the other kinds, so their model is made of
/// [kinds], the models of those by the names that the workspace has for them.
GlossJsonObject presetsJsonSchema(Map<String, GlossJsonObject> kinds) {
  final Map<String, GlossJsonObject> values = <String, GlossJsonObject>{
    for (final String kind in DocumentPresets.kinds) kind: _anyValues,
    for (final MapEntry<String, GlossJsonObject> entry in kinds.entries)
      ?DocumentPresets.collection(_wireKind(entry.key)): _valuesOf(entry.value),
  };
  return GlossJsonObject(
    fields: <GlossJsonField>[
      const GlossJsonField(
        key: 'schemaVersion',
        type: GlossJsonType.integer,
        title: 'Schema version',
        summary: 'Preset catalog schema version.',
        values: <GlossJsonValue>[GlossJsonValue('1')],
        defaultLiteral: '1',
      ),
      const GlossJsonField(
        key: 'revision',
        type: GlossJsonType.integer,
        title: 'Revision',
        summary: 'Server-owned revision.',
        defaultLiteral: '1',
      ),
      GlossJsonField(
        key: 'defaults',
        type: GlossJsonType.object,
        title: 'Defaults',
        summary: 'Values inherited by every document in the collection.',
        node: GlossJsonObject(
          fields: <GlossJsonField>[
            for (final MapEntry<String, GlossJsonObject> entry
                in values.entries)
              GlossJsonField(
                key: entry.key,
                type: GlossJsonType.object,
                title: entry.key,
                summary: 'Collection defaults.',
                node: entry.value,
              ),
          ],
        ),
      ),
      GlossJsonField(
        key: 'presets',
        type: GlossJsonType.object,
        title: 'Presets',
        summary: 'Named presets grouped by collection.',
        node: GlossJsonObject(
          fields: <GlossJsonField>[
            for (final MapEntry<String, GlossJsonObject> entry
                in values.entries)
              GlossJsonField(
                key: entry.key,
                type: GlossJsonType.object,
                title: entry.key,
                summary: 'Named presets in this collection.',
                node: GlossJsonObject(
                  openKeyType: GlossJsonType.object,
                  openKeySummary: 'A preset contains optional extends and an object named values.',
                  openKeyNode: _presetOf(entry.value),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

GlossJsonObject _presetOf(GlossJsonObject values) => GlossJsonObject(
  fields: <GlossJsonField>[
    const GlossJsonField(
      key: 'extends',
      type: GlossJsonType.string,
      title: 'Extends',
      summary: 'Optional parent preset name in this collection.',
    ),
    GlossJsonField(
      key: 'values',
      type: GlossJsonType.object,
      title: 'Preset values',
      summary: 'Preset values',
      node: values,
    ),
  ],
);

/// The model of a document without what belongs to one document alone.
GlossJsonObject _valuesOf(GlossJsonObject model) => GlossJsonObject(
  fields: <GlossJsonField>[
    for (final GlossJsonField field in model.fields)
      if (!DocumentPresets.identity.contains(field.key)) field,
  ],
  discriminator: model.discriminator,
  variants: model.variants,
  openKeyType: model.openKeyType,
  openKeyTitle: model.openKeyTitle,
  openKeySummary: model.openKeySummary,
  openKeyNode: model.openKeyNode,
);

/// `bubbleStyle` is `bubble-style` on the way to a server.
String _wireKind(String name) => name.replaceAllMapped(
  RegExp('[A-Z]'),
  (Match capital) => '-${capital.group(0)!.toLowerCase()}',
);
