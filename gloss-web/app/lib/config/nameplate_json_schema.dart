import '../logic/json_schema.dart';
import 'gloss_json_schema.dart';
import 'nametag_json_schema.dart';

final GlossJsonObject _presentation = GlossJsonObject(
  fields: <GlossJsonField>[
    const GlossJsonField(
      key: 'lines',
      type: GlossJsonType.array,
      title: 'Lines',
      summary: 'Up to 16 lines of text, the first one on top.',
      node: GlossJsonArray(
        itemType: GlossJsonType.object,
        itemTitle: 'Line',
        item: GlossJsonObject(
          fields: <GlossJsonField>[
            GlossJsonField(
              key: 'text',
              type: GlossJsonType.string,
              title: 'Text',
              summary: 'Text',
              defaultLiteral: '""',
            ),
            glossShowField,
          ],
        ),
      ),
    ),
    const GlossJsonField(
      key: 'healthBar',
      type: GlossJsonType.object,
      title: 'Health bar',
      summary: 'Signs and colors of the health bar.',
      node: glossHealthBarNode,
    ),
    const GlossJsonField(
      key: 'healthSegments',
      type: GlossJsonType.integer,
      title: 'Health segments',
      summary: 'Signs in the health bar, 1 through 40.',
      defaultLiteral: '10',
    ),
    glossDisplayStyleField,
    glossHologramBoxField,
    const GlossJsonField(
      key: 'offset',
      type: GlossJsonType.number,
      title: 'Offset',
      summary: 'Blocks above the head, -2 through 8.',
      defaultLiteral: '0.3',
    ),
    const GlossJsonField(
      key: 'hideSneaking',
      type: GlossJsonType.boolean,
      title: 'Hide while sneaking',
      summary: 'Hide while sneaking',
      defaultLiteral: 'true',
    ),
    const GlossJsonField(
      key: 'hideInvisible',
      type: GlossJsonType.boolean,
      title: 'Hide invisible players',
      summary: 'Hide invisible players',
      defaultLiteral: 'true',
    ),
    const GlossJsonField(
      key: 'hideSpectator',
      type: GlossJsonType.boolean,
      title: 'Hide spectators',
      summary: 'Hide spectators',
      defaultLiteral: 'true',
    ),
    const GlossJsonField(
      key: 'includeNpcs',
      type: GlossJsonType.boolean,
      title: 'Include NPCs',
      summary: 'Include NPCs',
      defaultLiteral: 'true',
    ),
    const GlossJsonField(
      key: 'showSelf',
      type: GlossJsonType.boolean,
      title: 'Show own plate',
      summary: 'Show own plate',
      defaultLiteral: 'false',
    ),
    const GlossJsonField(
      key: 'relations',
      type: GlossJsonType.array,
      title: 'Relations',
      summary: 'Color of the whole plate; the first match wins.',
      node: GlossJsonArray(
        itemType: GlossJsonType.object,
        itemTitle: 'Relation',
        item: GlossJsonObject(
          fields: <GlossJsonField>[
            GlossJsonField(
              key: 'when',
              type: GlossJsonType.string,
              title: 'Condition',
              summary: 'Condition',
              docKey: 'condition.when',
              defaultLiteral: '"true"',
            ),
            GlossJsonField(
              key: 'color',
              type: GlossJsonType.string,
              title: 'Color code',
              summary: 'Color code',
              defaultLiteral: '""',
            ),
          ],
        ),
      ),
    ),
  ],
);

/// `NameplateDoc.java`: the plate over a player.
final GlossJsonObject glossNameplateJsonSchema = GlossJsonObject(
  fields: <GlossJsonField>[
    ...glossWornHeadFields,
    ...glossWornLookFields(_presentation),
  ],
);
