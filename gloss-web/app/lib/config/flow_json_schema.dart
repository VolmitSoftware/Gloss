import '../logic/json_schema.dart';
import 'gloss_menu_json_schema.dart';

/// The shape of an action, for the lists that stand inside of one.
GlossJsonNode glossAction() => glossActionNode;

GlossJsonNode _step() => _stepNode;

final GlossJsonObject _stepNode = GlossJsonObject(
  discriminator: glossActionNode.discriminator,
  fields: <GlossJsonField>[
    ...glossActionNode.fields,
    const GlossJsonField(
      key: 'atTicks',
      type: GlossJsonType.integer,
      title: 'At ticks',
      summary:
          'Ticks after the start of the sequence. Without it the step runs '
          'with the one before.',
    ),
  ],
  variants: glossActionNode.variants,
);

const GlossJsonArray _list = GlossJsonArray(
  later: glossAction,
  itemType: GlossJsonType.object,
  itemTitle: 'Action',
  itemSummary: 'An ordinary Gloss action.',
);

const GlossJsonField _then = GlossJsonField(
  key: 'then',
  type: GlossJsonType.array,
  title: 'Then',
  summary: 'Actions that run when it holds.',
  node: _list,
);
const GlossJsonField _else = GlossJsonField(
  key: 'else',
  type: GlossJsonType.array,
  title: 'Otherwise',
  summary: 'Actions that run when it does not hold.',
  node: _list,
);
const GlossJsonField _stateKey = GlossJsonField(
  key: 'key',
  type: GlossJsonType.string,
  title: 'State key',
  summary: 'One of the declared state keys.',
);
const GlossJsonField _stateTarget = GlossJsonField(
  key: 'target',
  type: GlossJsonType.string,
  title: 'Target',
  summary: 'The player whose state changes.',
  values: <GlossJsonValue>[
    GlossJsonValue('"viewer"'),
    GlossJsonValue('"subject"'),
    GlossJsonValue('"source"'),
  ],
);

/// What the actions have that decide which others run and when.
const Map<String, List<GlossJsonField>>
glossFlowVariants = <String, List<GlossJsonField>>{
  'sequence': <GlossJsonField>[
    GlossJsonField(
      key: 'skippable',
      type: GlossJsonType.boolean,
      title: 'Skippable',
      summary: 'Lets the player end it by sneaking.',
      defaultLiteral: 'false',
    ),
    GlossJsonField(
      key: 'once',
      type: GlossJsonType.string,
      title: 'State key',
      summary:
          'A yes or no key of the player. It is set at the end, and then the '
          'sequence does not run again.',
    ),
    GlossJsonField(
      key: 'steps',
      type: GlossJsonType.array,
      title: 'Steps',
      summary: 'Actions that run one after the other.',
      node: GlossJsonArray(
        later: _step,
        itemType: GlossJsonType.object,
        itemTitle: 'Action',
        itemSummary: 'An ordinary Gloss action.',
      ),
    ),
    GlossJsonField(
      key: 'onSkip',
      type: GlossJsonType.array,
      title: 'When skipped',
      summary: 'Actions that run when the player ends it.',
      node: _list,
    ),
  ],
  'parallel': <GlossJsonField>[
    GlossJsonField(
      key: 'branches',
      type: GlossJsonType.array,
      title: 'Branches',
      summary: 'Lists of actions that start together.',
      node: GlossJsonArray(
        item: _list,
        itemType: GlossJsonType.array,
        itemTitle: 'Branch',
        itemSummary: 'Actions that run one after the other.',
      ),
    ),
  ],
  'repeat': <GlossJsonField>[
    GlossJsonField(
      key: 'times',
      type: GlossJsonType.integer,
      title: 'Count',
      summary: 'How often the steps run, 1 to 100000.',
    ),
    GlossJsonField(
      key: 'everyTicks',
      type: GlossJsonType.integer,
      title: 'Interval',
      summary: 'Ticks between two rounds. Without it 1024 rounds are the most.',
    ),
    GlossJsonField(
      key: 'while',
      type: GlossJsonType.string,
      title: 'While',
      summary: 'Stops as soon as this is false.',
    ),
    GlossJsonField(
      key: 'steps',
      type: GlossJsonType.array,
      title: 'Steps',
      summary: 'Actions that run one after the other.',
      node: _list,
    ),
  ],
  'if': <GlossJsonField>[
    GlossJsonField(
      key: 'when',
      type: GlossJsonType.string,
      title: 'Condition',
      summary: 'Decides which of the two lists runs.',
    ),
    _then,
    _else,
  ],
  'switch': <GlossJsonField>[
    GlossJsonField(
      key: 'on',
      type: GlossJsonType.string,
      title: 'Expression',
      summary: 'The value that is looked up in the cases.',
    ),
    GlossJsonField(
      key: 'cases',
      type: GlossJsonType.object,
      title: 'Cases',
      summary: 'Actions for each value.',
      node: GlossJsonObject(
        openKeyType: GlossJsonType.array,
        openKeyTitle: 'Case',
        openKeySummary: 'Actions that run for this value.',
        openKeyNode: _list,
      ),
    ),
    GlossJsonField(
      key: 'default',
      type: GlossJsonType.array,
      title: 'Otherwise',
      summary: 'Actions for every other value.',
      node: _list,
    ),
  ],
  'chance': <GlossJsonField>[
    GlossJsonField(
      key: 'percent',
      type: GlossJsonType.number,
      title: 'Percent',
      summary: 'How likely it is, 0 to 100.',
    ),
    _then,
    _else,
  ],
  'delay': <GlossJsonField>[
    GlossJsonField(
      key: 'ticks',
      type: GlossJsonType.integer,
      title: 'Duration',
      summary: 'Ticks before the next action runs.',
    ),
  ],
  'cooldown': <GlossJsonField>[
    GlossJsonField(
      key: 'key',
      type: GlossJsonType.string,
      title: 'Name',
      summary: 'Actions with the same name wait for each other.',
    ),
    GlossJsonField(
      key: 'ticks',
      type: GlossJsonType.integer,
      title: 'Duration',
      summary: 'Ticks until it is ready again.',
    ),
    _then,
    _else,
  ],
  'setState': <GlossJsonField>[
    _stateKey,
    GlossJsonField(
      key: 'value',
      type: GlossJsonType.string,
      title: 'Value',
      summary: 'An expression whose result is stored.',
    ),
    _stateTarget,
  ],
  'addState': <GlossJsonField>[
    _stateKey,
    GlossJsonField(
      key: 'value',
      type: GlossJsonType.string,
      title: 'Value',
      summary: 'An expression whose number is added.',
    ),
    _stateTarget,
  ],
  'clearState': <GlossJsonField>[_stateKey, _stateTarget],
  'emit': <GlossJsonField>[
    GlossJsonField(
      key: 'name',
      type: GlossJsonType.string,
      title: 'Name',
      summary: 'The name that the trigger waits for.',
    ),
    GlossJsonField(
      key: 'args',
      type: GlossJsonType.object,
      title: 'Arguments',
      summary: 'Values that the trigger gets with the event.',
      node: GlossJsonObject(openKeyType: GlossJsonType.any),
    ),
  ],
};
