import '../logic/json_schema.dart';

GlossJsonField _field(
  String key,
  GlossJsonType type,
  String title, {
  String? doc,
  List<GlossJsonValue> values = const <GlossJsonValue>[],
  GlossJsonNode? node,
}) => GlossJsonField(
  key: key,
  type: type,
  title: title,
  summary: title,
  docKey: doc == null ? null : 'panel.$doc',
  values: values,
  node: node,
);

GlossJsonField _owned(String key, GlossJsonType type) =>
    _field(key, type, 'Server-owned identity', doc: 'identity');

/// The world panel that is linked to a flow map, as `RuntimePanelDefinition`
/// reads it. Every key has to be there, so none has a default.
final GlossJsonObject worldPanelJsonSchema = GlossJsonObject(
  fields: <GlossJsonField>[
    _owned('schemaVersion', GlossJsonType.integer),
    _owned('id', GlossJsonType.string),
    _owned('uuid', GlossJsonType.string),
    _owned('revision', GlossJsonType.integer),
    _field('rootMenuId', GlossJsonType.string, 'Root menu', doc: 'rootMenuId'),
    _field(
      'transform',
      GlossJsonType.object,
      'Position',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          for (final String key in const <String>['worldKey', 'worldUuid'])
            _field(key, GlossJsonType.string, 'World', doc: 'transform.world'),
          for (final String key in const <String>['x', 'y', 'z'])
            _field(
              key,
              GlossJsonType.number,
              key.toUpperCase(),
              doc: 'transform.position',
            ),
          for (final String key in const <String>['yaw', 'pitch', 'roll'])
            _field(
              key,
              GlossJsonType.number,
              'Rotation',
              doc: 'transform.rotation',
            ),
          _field(
            'scale',
            GlossJsonType.number,
            'Scale',
            doc: 'transform.scale',
          ),
        ],
      ),
    ),
    _field(
      'follow',
      GlossJsonType.object,
      'Follow mode',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          _field(
            'mode',
            GlossJsonType.string,
            'Follow mode',
            doc: 'follow.mode',
            values: const <GlossJsonValue>[
              GlossJsonValue('"none"', summary: 'Fixed in world'),
              GlossJsonValue('"player"', summary: 'Follow a player'),
            ],
          ),
          _field(
            'targetPlayerUuid',
            GlossJsonType.any,
            'Player UUID',
            doc: 'follow.targetPlayerUuid',
          ),
          _field(
            'rotation',
            GlossJsonType.string,
            'Rotation behavior',
            doc: 'follow.rotation',
            values: const <GlossJsonValue>[
              GlossJsonValue('"fixed"', summary: 'Keep fixed orientation'),
              GlossJsonValue('"yaw"', summary: 'Follow yaw'),
              GlossJsonValue('"full"', summary: 'Follow yaw and pitch'),
            ],
          ),
        ],
      ),
    ),
    _field(
      'visibility',
      GlossJsonType.object,
      'Audience',
      node: GlossJsonObject(
        fields: <GlossJsonField>[
          _field(
            'mode',
            GlossJsonType.string,
            'Audience',
            doc: 'visibility.mode',
            values: const <GlossJsonValue>[
              GlossJsonValue('"public"', summary: 'Public'),
              GlossJsonValue('"permission"', summary: 'Permission required'),
              GlossJsonValue('"hidden"', summary: 'Hidden'),
            ],
          ),
          _field(
            'viewPermission',
            GlossJsonType.any,
            'View permission',
            doc: 'visibility.viewPermission',
          ),
          _field(
            'interactPermission',
            GlossJsonType.any,
            'Interaction permission',
            doc: 'visibility.interactPermission',
          ),
          _field(
            'viewRange',
            GlossJsonType.number,
            'View range',
            doc: 'visibility.viewRange',
          ),
          _field(
            'interactionRange',
            GlossJsonType.number,
            'Interaction range',
            doc: 'visibility.interactionRange',
          ),
        ],
      ),
    ),
    const GlossJsonField(
      key: 'show',
      type: GlossJsonType.any,
      title: 'Show condition',
      summary: 'Boolean or visibility expression.',
      defaultLiteral: 'true',
    ),
  ],
);
