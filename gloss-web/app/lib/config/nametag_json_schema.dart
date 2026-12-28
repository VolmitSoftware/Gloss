import '../logic/json_schema.dart';
import '../model/gloss_nametag.dart';
import 'catalog_document_schema.dart';

const GlossJsonField _priority = GlossJsonField(
  key: 'priority',
  type: GlossJsonType.integer,
  title: 'Priority',
  summary: 'Highest matching priority wins.',
  defaultLiteral: '0',
);
const GlossJsonField _when = GlossJsonField(
  key: 'when',
  type: GlossJsonType.string,
  title: 'Condition',
  summary: 'Condition',
  docKey: 'condition.when',
  defaultLiteral: '"true"',
);
const GlossJsonField _permission = GlossJsonField(
  key: 'permission',
  type: GlossJsonType.string,
  title: 'Required permission',
  summary: 'Permission of the player who wears it. Blank allows everybody.',
  defaultLiteral: '""',
);

/// What a nametag and a nameplate begin with: which document a player wears.
const List<GlossJsonField> glossWornHeadFields = <GlossJsonField>[
  ...glossEnvelopeFields,
  GlossJsonField(
    key: 'show',
    type: GlossJsonType.any,
    title: 'Show condition',
    summary: 'Boolean or visibility expression.',
    defaultLiteral: 'true',
  ),
  GlossJsonField(
    key: 'select',
    type: GlossJsonType.object,
    title: 'Assignment',
    summary: 'Who wears it.',
    node: GlossJsonObject(
      fields: <GlossJsonField>[_priority, _when, _permission],
    ),
  ),
];

/// The same presentation, once for everybody and once more for each look.
List<GlossJsonField> glossWornLookFields(GlossJsonObject presentation) {
  final GlossJsonField field = GlossJsonField(
    key: 'presentation',
    type: GlossJsonType.object,
    title: 'Presentation',
    summary: 'What shows.',
    node: presentation,
  );
  return <GlossJsonField>[
    field,
    GlossJsonField(
      key: 'variants',
      type: GlossJsonType.array,
      title: 'Variants',
      summary: 'Highest matching priority wins.',
      node: GlossJsonArray(
        itemType: GlossJsonType.object,
        itemTitle: 'Variant',
        item: GlossJsonObject(
          fields: <GlossJsonField>[
            const GlossJsonField(
              key: 'id',
              type: GlossJsonType.string,
              title: 'Variant id',
              summary: 'Stable unique id; smaller ids win priority ties.',
            ),
            _priority,
            _when,
            _permission,
            field,
          ],
        ),
      ),
    ),
  ];
}

List<GlossJsonValue> _values(List<String> tokens) => <GlossJsonValue>[
  for (final String token in tokens) GlossJsonValue('"$token"'),
];

const List<String> _colors = <String>[
  'white',
  'gray',
  'dark_gray',
  'black',
  'red',
  'dark_red',
  'gold',
  'yellow',
  'green',
  'dark_green',
  'aqua',
  'dark_aqua',
  'blue',
  'dark_blue',
  'light_purple',
  'dark_purple',
];

final GlossJsonObject _presentation = GlossJsonObject(
  fields: <GlossJsonField>[
    const GlossJsonField(
      key: 'prefix',
      type: GlossJsonType.string,
      title: 'Prefix',
      summary: 'Text before the player name.',
      defaultLiteral: '""',
    ),
    const GlossJsonField(
      key: 'suffix',
      type: GlossJsonType.string,
      title: 'Suffix',
      summary: 'Text after the player name.',
      defaultLiteral: '""',
    ),
    GlossJsonField(
      key: 'color',
      type: GlossJsonType.string,
      title: 'Name color',
      summary: 'Color of the player name and of its glow.',
      defaultLiteral: '"white"',
      values: _values(_colors),
    ),
    GlossJsonField(
      key: 'nameTagVisibility',
      type: GlossJsonType.string,
      title: 'Name visibility',
      summary: 'Who sees the name above the player.',
      defaultLiteral: '"always"',
      values: _values(glossNametagVisibilities),
    ),
    GlossJsonField(
      key: 'collision',
      type: GlossJsonType.string,
      title: 'Collision',
      summary: 'Whom the player pushes.',
      defaultLiteral: '"always"',
      values: _values(glossNametagCollisions),
    ),
  ],
);

/// `NametagDoc.java`: the team style of a player.
final GlossJsonObject glossNametagJsonSchema = GlossJsonObject(
  fields: <GlossJsonField>[
    ...glossWornHeadFields,
    ...glossWornLookFields(_presentation),
  ],
);
