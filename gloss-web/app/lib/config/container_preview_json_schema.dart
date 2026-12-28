import '../logic/json_schema.dart';
import '../model/preview_doc.dart' show previewElementTypes;
import 'gloss_menu_json_schema.dart';

/// A key that a text explains already, under `preview.` and [doc].
GlossJsonField _field(
  String key,
  GlossJsonType type,
  String title,
  String doc, {
  String? standard,
  List<GlossJsonValue> values = const <GlossJsonValue>[],
  GlossJsonNode? node,
}) => GlossJsonField(
  key: key,
  type: type,
  title: title,
  summary: title,
  docKey: 'preview.$doc',
  defaultLiteral: standard,
  values: values,
  node: node,
);

const GlossJsonArray _names = GlossJsonArray(
  itemType: GlossJsonType.string,
  itemTitle: 'Name',
);

/// What a preview is drawn for. A target of its own has the same keys.
GlossJsonObject _match(String doc) => GlossJsonObject(
  fields: <GlossJsonField>[
    _field(
      'blocks',
      GlossJsonType.array,
      'Blocks',
      '$doc.blocks',
      node: _names,
    ),
    _field(
      'entities',
      GlossJsonType.array,
      'Entities',
      '$doc.entities',
      node: _names,
    ),
    if (doc == 'match') ...<GlossJsonField>[
      _field(
        'special',
        GlossJsonType.string,
        'Special',
        'match.special',
        values: const <GlossJsonValue>[
          GlossJsonValue('"enderChest"', summary: 'Ender chest'),
          GlossJsonValue('"locked"', summary: 'Locked'),
          GlossJsonValue(
            '"anyInventoryHolder"',
            summary: 'Any inventory holder',
          ),
        ],
      ),
      _field(
        'priority',
        GlossJsonType.integer,
        'Priority',
        'match.priority',
        standard: '0',
      ),
    ],
    _field(
      'vars',
      GlossJsonType.object,
      'Variables',
      '$doc.vars',
      node: const GlossJsonObject(
        openKeyType: GlossJsonType.any,
        openKeyTitle: 'Variable',
        openKeySummary: 'An expression reads it as vars and its name.',
      ),
    ),
  ],
);

final GlossJsonObject _card = GlossJsonObject(
  fields: <GlossJsonField>[
    _field(
      'show',
      GlossJsonType.any,
      'Show condition',
      'card.show',
      standard: 'true',
    ),
    _field(
      'framed',
      GlossJsonType.any,
      'Framed',
      'card.framed',
      standard: 'true',
    ),
    _field('title', GlossJsonType.string, 'Title', 'card.title'),
    _field('accent', GlossJsonType.string, 'Accent', 'card.accent'),
    _field(
      'minHalfWidth',
      GlossJsonType.integer,
      'Min half width',
      'card.minHalfWidth',
      standard: '82',
    ),
    _field(
      'padding',
      GlossJsonType.integer,
      'Padding',
      'card.padding',
      standard: '7',
    ),
    _field(
      'borderWidth',
      GlossJsonType.integer,
      'Border width',
      'card.borderWidth',
      standard: '3',
    ),
    _field(
      'trayPadding',
      GlossJsonType.integer,
      'Tray padding',
      'card.trayPadding',
      standard: '4',
    ),
    _field(
      'titleHeight',
      GlossJsonType.integer,
      'Title height',
      'card.titleHeight',
      standard: '17',
    ),
    _field(
      'titleGap',
      GlossJsonType.integer,
      'Title gap',
      'card.titleGap',
      standard: '6',
    ),
    _field(
      'backgroundArgb',
      GlossJsonType.string,
      'Background ARGB',
      'card.backgroundArgb',
      standard: '"#F21B1B22"',
    ),
    _field(
      'trayArgb',
      GlossJsonType.string,
      'Tray ARGB',
      'card.trayArgb',
      standard: '"#FF33333E"',
    ),
    _field(
      'borderArgb',
      GlossJsonType.string,
      'Border ARGB',
      'card.borderArgb',
    ),
    _field('titleArgb', GlossJsonType.string, 'Title ARGB', 'card.titleArgb'),
  ],
);

final GlossJsonObject _repeat = GlossJsonObject(
  fields: <GlossJsonField>[
    _field('count', GlossJsonType.any, 'Count', 'repeat.count'),
    _field(
      'var',
      GlossJsonType.string,
      'Loop variable',
      'repeat.var',
      standard: '"i"',
    ),
  ],
);

GlossJsonField _z(String standard) => _field(
  'z',
  GlossJsonType.any,
  'Depth order',
  'element.z',
  standard: standard,
);

final GlossJsonField _color = _field(
  'color',
  GlossJsonType.any,
  'Color',
  'element.color',
);

final GlossJsonField _size = _field(
  'size',
  GlossJsonType.any,
  'Size',
  'element.size',
);

/// A number may stand as an expression wherever the type is open.
final GlossJsonObject _element = GlossJsonObject(
  discriminator: 'type',
  fields: <GlossJsonField>[
    _field(
      'type',
      GlossJsonType.string,
      'Type',
      'element.type',
      values: <GlossJsonValue>[
        for (final String type in previewElementTypes)
          GlossJsonValue('"$type"'),
      ],
    ),
    _field(
      'show',
      GlossJsonType.any,
      'Show condition',
      'element.show',
      standard: 'true',
    ),
    _field('x', GlossJsonType.any, 'X', 'element.x', standard: '0'),
    _field('y', GlossJsonType.any, 'Y', 'element.y', standard: '0'),
    _field(
      'visible',
      GlossJsonType.any,
      'Visible',
      'element.visible',
      standard: 'true',
    ),
    _field(
      'repeat',
      GlossJsonType.object,
      'Repeat',
      'element.repeat',
      node: _repeat,
    ),
    _field(
      'style',
      GlossJsonType.object,
      'Display style',
      'element.style',
      node: glossIconStyleNode,
    ),
  ],
  variants: <String, List<GlossJsonField>>{
    'panel': <GlossJsonField>[
      _z('1'),
      _field('width', GlossJsonType.any, 'Width', 'element.width'),
      _field('height', GlossJsonType.any, 'Height', 'element.height'),
      _color,
    ],
    'cell': <GlossJsonField>[_z('4'), _size, _color],
    'slot': <GlossJsonField>[
      _z('4'),
      _size,
      _field('index', GlossJsonType.any, 'Index', 'element.index'),
      _field(
        'wellColor',
        GlossJsonType.any,
        'Well color',
        'element.wellColor',
        standard: '"#FF15151B"',
      ),
    ],
    'label': <GlossJsonField>[
      _z('6'),
      _field('text', GlossJsonType.string, 'Text', 'element.text'),
      _field(
        'background',
        GlossJsonType.any,
        'Background',
        'element.background',
      ),
      _field(
        'box',
        GlossJsonType.object,
        'Box decoration',
        'element.box',
        node: glossHologramBoxNode,
      ),
    ],
  },
);

/// `PreviewDocumentParser.java`: the card that shows what is in a container.
/// It has neither a version nor a revision.
final GlossJsonObject glossContainerPreviewJsonSchema = GlossJsonObject(
  fields: <GlossJsonField>[
    _field(
      'show',
      GlossJsonType.any,
      'Show condition',
      'show',
      standard: 'true',
    ),
    _field('scale', GlossJsonType.number, 'Scale', 'scale', standard: '0.65'),
    _field(
      'viewDistance',
      GlossJsonType.number,
      'View distance',
      'viewDistance',
      standard: '10',
    ),
    _field(
      'contentRefreshTicks',
      GlossJsonType.integer,
      'Content refresh ticks',
      'contentRefreshTicks',
      standard: '4',
    ),
    _field(
      'accessCheckTicks',
      GlossJsonType.integer,
      'Access check ticks',
      'accessCheckTicks',
      standard: '10',
    ),
    _field(
      'textStyle',
      GlossJsonType.object,
      'Text style',
      'textStyle',
      node: glossIconStyleNode,
    ),
    _field(
      'itemStyle',
      GlossJsonType.object,
      'Item style',
      'itemStyle',
      node: glossIconStyleNode,
    ),
    _field(
      'match',
      GlossJsonType.object,
      'Match',
      'match',
      node: _match('match'),
    ),
    _field(
      'variants',
      GlossJsonType.array,
      'Targets',
      'variants',
      node: GlossJsonArray(
        itemType: GlossJsonType.object,
        itemTitle: 'Target',
        item: _match('variant'),
      ),
    ),
    _field('card', GlossJsonType.object, 'Card', 'card', node: _card),
    _field(
      'elements',
      GlossJsonType.array,
      'Elements',
      'elements',
      node: GlossJsonArray(
        itemType: GlossJsonType.object,
        itemTitle: 'Element',
        item: _element,
      ),
    ),
    glossParticleLayersField,
  ],
);
