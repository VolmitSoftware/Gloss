import '../logic/json_schema.dart';
import '../model/gloss_marker.dart' show glossMarkerDefaultMaxDistance;
import 'catalog_document_schema.dart';
import 'gloss_json_schema.dart';
import 'gloss_menu_json_schema.dart' show glossIconNode;

const GlossJsonField _enabled = GlossJsonField(
  key: 'enabled',
  type: GlossJsonType.boolean,
  title: 'Enabled',
  summary: 'Enabled',
  defaultLiteral: 'false',
);

/// `MarkerDoc.java`: a place that a player is led to.
final GlossJsonObject glossMarkerJsonSchema = GlossJsonObject(
  fields: <GlossJsonField>[
    ...glossEnvelopeFields,
    glossShowField,
    const GlossJsonField(
      key: 'anchor',
      type: GlossJsonType.object,
      title: 'Anchor',
      summary:
          'Choose a complete world position, an entity UUID, or a player name.',
      node: glossAnchorNode,
    ),
    const GlossJsonField(
      key: 'label',
      type: GlossJsonType.string,
      title: 'Label',
      summary: 'Text at the marker. It can read marker.distance and marker.id.',
      defaultLiteral: '""',
    ),
    GlossJsonField(
      key: 'icon',
      type: GlossJsonType.object,
      title: 'Icon',
      summary: 'Icon',
      node: glossIconNode,
    ),
    glossDisplayStyleField,
    glossHologramBoxField,
    const GlossJsonField(
      key: 'color',
      type: GlossJsonType.string,
      title: 'Color',
      summary: 'Use a #RRGGBB color.',
      defaultLiteral: '"#FFFFFF"',
    ),
    const GlossJsonField(
      key: 'distanceScale',
      type: GlossJsonType.string,
      title: 'Distance scale',
      summary: 'Expression for the size of the label.',
    ),
    const GlossJsonField(
      key: 'hideWithin',
      type: GlossJsonType.number,
      title: 'Hide within',
      summary: 'Blocks around the marker in which it does not show.',
      defaultLiteral: '0',
    ),
    GlossJsonField(
      key: 'maxDistance',
      type: GlossJsonType.number,
      title: 'Max distance',
      summary: 'Blocks from which on it does not show.',
      defaultLiteral: '${glossMarkerDefaultMaxDistance.round()}',
    ),
    const GlossJsonField(
      key: 'beam',
      type: GlossJsonType.object,
      title: 'Beam',
      summary: 'A column of light at the marker.',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          _enabled,
          GlossJsonField(
            key: 'glowColor',
            type: GlossJsonType.string,
            title: 'Glow color',
            summary: 'Use a #RRGGBB color.',
          ),
          GlossJsonField(
            key: 'height',
            type: GlossJsonType.number,
            title: 'Height',
            summary: 'Height',
            defaultLiteral: '48',
          ),
          GlossJsonField(
            key: 'width',
            type: GlossJsonType.number,
            title: 'Width',
            summary: 'Width',
            defaultLiteral: '0.25',
          ),
          GlossJsonField(
            key: 'material',
            type: GlossJsonType.string,
            title: 'Material',
            summary: 'Material',
            defaultLiteral: '"minecraft:white_stained_glass"',
          ),
        ],
      ),
    ),
    const GlossJsonField(
      key: 'edge',
      type: GlossJsonType.object,
      title: 'Edge arrow',
      summary: 'An arrow at the edge of the screen while it is out of view.',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          _enabled,
          GlossJsonField(
            key: 'margin',
            type: GlossJsonType.number,
            title: 'Margin',
            summary: 'Margin',
            defaultLiteral: '0.8',
          ),
          GlossJsonField(
            key: 'arrow',
            type: GlossJsonType.string,
            title: 'Arrow',
            summary: 'A sign that points to the right. Empty hides it.',
            defaultLiteral: '"&f>"',
          ),
        ],
      ),
    ),
    const GlossJsonField(
      key: 'trail',
      type: GlossJsonType.object,
      title: 'Trail',
      summary: 'Particles from the viewer to the marker.',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          _enabled,
          GlossJsonField(
            key: 'color',
            type: GlossJsonType.string,
            title: 'Color',
            summary: 'Use a #RRGGBB color.',
            defaultLiteral: '"#ffffff"',
          ),
          GlossJsonField(
            key: 'particle',
            type: GlossJsonType.string,
            title: 'Particle',
            summary: 'Particle',
            defaultLiteral: '"minecraft:end_rod"',
          ),
          GlossJsonField(
            key: 'spacing',
            type: GlossJsonType.number,
            title: 'Spacing',
            summary: 'Spacing',
            defaultLiteral: '2',
          ),
          GlossJsonField(
            key: 'maxPoints',
            type: GlossJsonType.integer,
            title: 'Maximum points',
            summary: 'Maximum points',
            defaultLiteral: '48',
          ),
        ],
      ),
    ),
    const GlossJsonField(
      key: 'audience',
      type: GlossJsonType.object,
      title: 'Audience',
      summary: 'Audience',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          GlossJsonField(
            key: 'when',
            type: GlossJsonType.any,
            title: 'Viewer condition',
            summary: 'Viewer condition',
            docKey: 'condition.when',
            defaultLiteral: 'true',
          ),
        ],
      ),
    ),
    const GlossJsonField(
      key: 'lifetimeTicks',
      type: GlossJsonType.integer,
      title: 'Lifetime',
      summary: 'Ticks for which a player sees it. 0 has no end.',
      defaultLiteral: '0',
    ),
    const GlossJsonField(
      key: 'waypoint',
      type: GlossJsonType.boolean,
      title: 'Locator bar',
      summary: 'Also shows it on the locator bar.',
      defaultLiteral: 'false',
    ),
  ],
);
