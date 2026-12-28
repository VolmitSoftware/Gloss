import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import '../scoreboard/game_rows.dart' show keysOf, listIsFull, numbered;
import 'glyph_rows.dart';

const JsonPath _glyphs = JsonPath('glyphs');
const JsonPath _overlays = JsonPath('overlays');
const JsonPath _styles = JsonPath('waypointStyles');

/// Glyphs and overlays share the letters of one font.
const int _picturesPerFont = 1024;
const int _stylesPerDocument = 128;

final PartGroup glyphGroup = PartGroup(
  id: 'glyphs',
  label: const Words('Glyphs'),
  list: _glyphs,
  line: _pictureLine,
  page: (PropertyContext _) => _glyphPage,
  add: <PartAdd>[
    PartAdd.by(
      const Words('Glyph'),
      run: (PropertyContext font) => _add(
        font,
        _glyphs,
        'glyph',
        taken: _pictureIds(font),
        limit: _picturesPerFont,
        start: const <String, Object?>{
          'image': '',
          'height': 8,
          'ascent': 7,
          'fallback': '',
          'frames': 1,
        },
      ),
    ),
  ],
);

final PartGroup overlayGroup = PartGroup(
  id: 'overlays',
  label: const Words('Overlays'),
  list: _overlays,
  line: _pictureLine,
  page: (PropertyContext _) => _overlayPage,
  add: <PartAdd>[
    PartAdd.by(
      const Words('Overlay'),
      run: (PropertyContext font) => _add(
        font,
        _overlays,
        'overlay',
        taken: _pictureIds(font),
        limit: _picturesPerFont,
        start: const <String, Object?>{
          'image': '',
          'height': 8,
          'ascent': 7,
          'anchor': 'center',
        },
      ),
    ),
  ],
);

final PartGroup waypointStyleGroup = PartGroup(
  id: 'waypoint-styles',
  label: const Words('Waypoint styles'),
  list: _styles,
  line: _styleLine,
  page: (PropertyContext _) => _stylePage,
  add: <PartAdd>[
    PartAdd.by(
      const Words('Waypoint style'),
      run: (PropertyContext font) => _add(
        font,
        _styles,
        'style',
        taken: keysOf(font, _styles).toList(),
        limit: _stylesPerDocument,
        start: <String, Object?>{
          'nearDistance': 128,
          'farDistance': 332,
          'sprites': <Object?>[SpritesRow.first()],
        },
      ),
    ),
  ],
);

/// The ids of all pictures of the font. One that stands twice is there twice,
/// so that the length is their number.
List<String> _pictureIds(PropertyContext font) => <String>[
  for (final JsonPath list in const <JsonPath>[_glyphs, _overlays])
    if (font.value(list) case final List<Object?> pictures)
      for (final Object? picture in pictures)
        picture is Map<String, Object?> ? '${picture['id'] ?? ''}' : '',
];

String? _add(
  PropertyContext font,
  JsonPath list,
  String stem, {
  required List<String> taken,
  required int limit,
  required Map<String, Object?> start,
}) {
  if (taken.length >= limit) return listIsFull(font, limit);
  final String id = numbered(stem, taken);
  final Object? all = font.value(list);
  final String? refused = font.document.insert(
    font.root.join(list),
    all is List<Object?> ? all.length : 0,
    <String, Object?>{'id': id, ...start},
    step: 'add $stem',
  );
  if (refused == null) return id;
  font.session.messages.problem(refused);
  return null;
}

PartLine _pictureLine(PropertyContext part) {
  final String image = part.text(const JsonPath('image'));
  return PartLine(
    partName(part),
    note: image.isEmpty ? null : image,
    leading: GlyphPicture(part, image),
  );
}

PartLine _styleLine(PropertyContext part) => PartLine(
  partName(part),
  leading: GlyphPicture(part, part.text(const JsonPath('sprites[0].image'))),
);

const List<RowSpec> _picture = <RowSpec>[
  NameRow.id(),
  ImageRow(JsonPath('image'), Words('Image')),
  NumberRow(
    JsonPath('height'),
    Words('Height'),
    unit: Words('px'),
    rule: NumberRule(min: 1, max: 256, whole: true),
  ),
  AscentRow(),
];

const PageSpec _glyphPage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'glyph',
    label: Words('Glyph'),
    open: true,
    rows: <RowSpec>[
      ..._picture,
      NumberRow(
        JsonPath('frames'),
        Words('Frames'),
        rule: NumberRule(min: 1, max: 256, whole: true),
      ),
      NumberRow(
        JsonPath('width'),
        Words('Width'),
        unit: Words('px'),
        rule: NumberRule(min: 0, max: 1024, whole: true, optional: true),
      ),
    ],
  ),
  GroupSpec(
    id: 'text',
    label: Words('Text'),
    open: true,
    rows: <RowSpec>[
      PickRow(
        JsonPath('emoji'),
        Words('Emoji'),
        catalog: Catalog.emoji,
        free: true,
      ),
      TextRow(JsonPath('fallback'), Words('Fallback'), preview: true),
    ],
  ),
]);

const PageSpec _overlayPage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'overlay',
    label: Words('Overlay'),
    open: true,
    rows: <RowSpec>[
      ..._picture,
      ChoiceRow(
        JsonPath('anchor'),
        Words('Anchor'),
        anyCase: true,
        options: <Choice>[
          ('top', Words('Top')),
          ('center', Words('Center')),
          ('bottom', Words('Bottom')),
        ],
      ),
    ],
  ),
]);

const PageSpec _stylePage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'style',
    label: Words('Waypoint style'),
    open: true,
    rows: <RowSpec>[
      NameRow.id(),
      NumberRow(
        JsonPath('nearDistance'),
        Words('Near distance'),
        unit: Words('blocks'),
        rule: NumberRule(min: 0, step: 0.5),
      ),
      NumberRow(
        JsonPath('farDistance'),
        Words('Far distance'),
        unit: Words('blocks'),
        rule: NumberRule(min: 0, step: 0.5),
      ),
    ],
  ),
  GroupSpec(
    id: 'sprites',
    label: Words('Sprites'),
    open: true,
    count: JsonPath('sprites'),
    rows: <RowSpec>[SpritesRow()],
  ),
]);
