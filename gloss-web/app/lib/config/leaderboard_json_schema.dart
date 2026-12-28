import '../logic/json_schema.dart';
import 'catalog_document_schema.dart';

/// `LeaderboardDoc.java`: what is counted, how many entries stay, which way
/// they sort and when a period starts over.
const GlossJsonObject glossLeaderboardJsonSchema = GlossJsonObject(
  fields: <GlossJsonField>[
    ...glossEnvelopeFields,
    GlossJsonField(
      key: 'source',
      type: GlossJsonType.object,
      title: 'Source',
      summary: 'What is counted.',
      node: _source,
    ),
    GlossJsonField(
      key: 'size',
      type: GlossJsonType.integer,
      title: 'Size',
      summary: 'How many entries are kept, 1 through 1000.',
      defaultLiteral: '10',
    ),
    GlossJsonField(
      key: 'order',
      type: GlossJsonType.string,
      title: 'Order',
      summary: 'Which end comes first.',
      defaultLiteral: '"desc"',
      values: <GlossJsonValue>[
        GlossJsonValue('"desc"', summary: 'Highest first'),
        GlossJsonValue('"asc"', summary: 'Lowest first'),
      ],
    ),
    GlossJsonField(
      key: 'reset',
      type: GlossJsonType.string,
      title: 'Reset',
      summary: 'When the count starts over, in UTC. All-time totals are kept as well.',
      defaultLiteral: '"never"',
      values: <GlossJsonValue>[
        GlossJsonValue('"never"'),
        GlossJsonValue('"hourly"'),
        GlossJsonValue('"daily"'),
        GlossJsonValue('"weekly"'),
        GlossJsonValue('"monthly"'),
      ],
    ),
    GlossJsonField(
      key: 'includeOffline',
      type: GlossJsonType.boolean,
      title: 'Include offline players',
      summary: 'Keeps the last value of players who are not online.',
      defaultLiteral: 'true',
    ),
    GlossJsonField(
      key: 'format',
      type: GlossJsonType.object,
      title: 'Format',
      summary: 'How an entry is written.',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          GlossJsonField(
            key: 'value',
            type: GlossJsonType.string,
            title: 'Value',
            summary: 'Text of the value. It can read value and name.',
            defaultLiteral: '"{{ value }}"',
          ),
          GlossJsonField(
            key: 'name',
            type: GlossJsonType.string,
            title: 'Name',
            summary: 'Text of the name. It can read value and name.',
            defaultLiteral: '"{{ name }}"',
          ),
        ],
      ),
    ),
    GlossJsonField(
      key: 'sample',
      type: GlossJsonType.object,
      title: 'Sampling',
      summary: 'How fast the players are read.',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          GlossJsonField(
            key: 'playersPerTick',
            type: GlossJsonType.integer,
            title: 'Players per tick',
            summary: 'How many players are read each tick, 1 through 64.',
            defaultLiteral: '8',
          ),
        ],
      ),
    ),
  ],
);

const GlossJsonField _placeholder = GlossJsonField(
  key: 'placeholder',
  type: GlossJsonType.string,
  title: 'Placeholder',
  summary: 'A PlaceholderAPI token, with or without the % signs.',
);

const GlossJsonObject _source = GlossJsonObject(
  discriminator: 'type',
  fields: <GlossJsonField>[
    GlossJsonField(
      key: 'type',
      type: GlossJsonType.string,
      title: 'Type',
      summary: 'Where the number comes from.',
      values: <GlossJsonValue>[
        GlossJsonValue('"statistic"', summary: 'Statistic of the game'),
        GlossJsonValue('"papi"', summary: 'Placeholder'),
        GlossJsonValue('"metric"', summary: 'Metric of a plugin'),
      ],
      defaultLiteral: '"statistic"',
    ),
  ],
  variants: <String, List<GlossJsonField>>{
    'statistic': <GlossJsonField>[
      GlossJsonField(
        key: 'statistic',
        type: GlossJsonType.string,
        title: 'Statistic',
        summary: 'Name of a Bukkit statistic, such as PLAY_ONE_MINUTE.',
      ),
      GlossJsonField(
        key: 'material',
        type: GlossJsonType.string,
        title: 'Material',
        summary: 'For a statistic that is counted per block or item.',
      ),
      GlossJsonField(
        key: 'entity',
        type: GlossJsonType.string,
        title: 'Entity',
        summary: 'For a statistic that is counted per entity type.',
      ),
    ],
    'papi': <GlossJsonField>[_placeholder],
    // The server also takes this name for a placeholder.
    'placeholder': <GlossJsonField>[_placeholder],
    'metric': <GlossJsonField>[
      GlossJsonField(
        key: 'key',
        type: GlossJsonType.string,
        title: 'Metric key',
        summary: 'Key of a metric that a plugin has for each player.',
      ),
    ],
  },
);
