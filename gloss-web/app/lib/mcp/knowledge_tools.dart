/// What files can hold and what they can name, from the formats and lists that
/// Properties and Code use.
library;

import 'dart:convert';

import 'package:mcp_link/mcp_link.dart';

import '../code/panel_json_schema.dart';
import '../config/field_docs.dart';
import '../config/gloss_json_schema.dart';
import '../dialogs/new_document_choice.dart' show templatesOf;
import '../doctype/doctype.dart';
import '../kinds/behavior/trigger_kind.dart';
import '../l10n/words.dart';
import '../logic/gloss_text.dart' show GlossEmojiEntry;
import '../logic/json_schema.dart';
import '../property/json_path.dart';
import '../services/catalogs.dart';
import '../state/workspace.dart';
import '../value/catalog.dart';
import '../value/expression_words.dart';
import '../value/game_words.dart' show kindVariables;
import '../value/insert_button.dart';
import '../value/name_source.dart';
import 'workspace_files.dart';

final class KnowledgeTools {
  const KnowledgeTools(this._files);

  /// More names than any list has.
  static const int _all = 1 << 30;

  final WorkspaceFiles _files;

  // --- schema -----------------------------------------------------------------

  Future<Json> schema(ToolCall call) async {
    final String kind = call.text('kind')!;
    final GlossJsonObject root = kind == DocumentTypes.panel.kind.name
        ? worldPanelJsonSchema
        : glossJsonSchemaFor(kind)!;
    final String? path = call.text('path');
    final Json? file;
    if (path == null) {
      file = null;
    } else {
      final WorkspaceDoc document = await _files.documentAt(path);
      if (document.kind.name != kind) {
        throw Refusal('$path is no $kind but a ${document.kind.name}.');
      }
      file = _files.fileOf(document);
    }
    final String pointer = call.text('at') ?? '';
    final JsonPath at = JsonPath.of(stepsTo(file, pointer));
    final GlossJsonField? field = at.field(root, file);
    final GlossJsonNode? shape = at.shape(root, file);
    final GlossJsonArray? list = switch (at.parent?.shape(root, file)) {
      final GlossJsonArray array => array,
      _ => null,
    };
    if (field == null && shape == null && list == null) {
      throw Refusal(
        'No field at $pointer. ${path == null ? 'Name a document with path where the field depends on a type, or begin' : 'Begin'} one level higher.',
      );
    }
    return <String, Object?>{
      'kind': kind,
      'at': pointer,
      if (field != null)
        ..._fieldJson(field)..remove('key')
      else if (list != null)
        ..._itemJson(list),
      ..._shapeJson(shape, value: at.read(file), type: call.text('type')),
    };
  }

  static Json _shapeJson(GlossJsonNode? shape, {Object? value, String? type}) {
    switch (shape) {
      case null:
        return const <String, Object?>{};
      case final GlossJsonArray array:
        final Object? first = value is List<Object?> ? value.firstOrNull : null;
        return <String, Object?>{
          'length': ?array.fixedLength,
          'items': <String, Object?>{
            ..._itemJson(array),
            ..._shapeJson(array.item, value: first, type: type),
          },
        };
      case final GlossJsonObject object:
        final String? tag =
            type ??
            switch (value) {
              final Json json when json[object.discriminator] is String =>
                json[object.discriminator]! as String,
              _ => null,
            };
        if (type != null && !object.variants.containsKey(type)) {
          throw Refusal(
            object.variants.isEmpty
                ? 'This place has no variants. Leave type out.'
                : 'No type $type here. There are: ${object.variants.keys.join(', ')}.',
          );
        }
        return <String, Object?>{
          if (object.discriminator != null) ...<String, Object?>{
            'variantsBy': object.discriminator,
            'variants': object.variants.keys.toList(),
            'variant': ?tag,
          },
          'fields': <Json>[
            for (final GlossJsonField each in object.fieldsFor(tag))
              if (!each.legacy) _fieldJson(each),
          ],
          if (object.openKeyType case final GlossJsonType values)
            'anyKey': <String, Object?>{
              'type': values.name,
              'about': ?_about(object.openKeyTitle, object.openKeySummary),
              ..._shapeJson(object.openKeyNode),
            },
        };
    }
  }

  static Json _itemJson(GlossJsonArray array) => <String, Object?>{
    'type': array.itemType.name,
    'about': ?_about(array.itemTitle, array.itemSummary),
    if (array.itemValues.isNotEmpty) 'choices': _choices(array.itemValues),
  };

  static Json _fieldJson(GlossJsonField field) => <String, Object?>{
    'key': field.key,
    'type': field.type.name,
    'about':
        ?switch (field.docKey) {
          final String key => huiFieldDoc(key)?.body,
          null => null,
        } ??
        _about(field.title, field.summary),
    if (field.values.isNotEmpty) 'choices': _choices(field.values),
    if (field.defaultLiteral case final String literal)
      'default': _valueOf(literal),
  };

  /// The words of the editor about a place, without the ones that only
  /// repeat its name.
  static String? _about(String? title, String? summary) => <String>[
    ?title,
    ?summary,
  ].where((String each) => each.isNotEmpty).lastOrNull;

  static List<Object?> _choices(List<GlossJsonValue> values) => <Object?>[
    for (final GlossJsonValue each in values)
      if (each.summary case final String about)
        <String, Object?>{'value': _valueOf(each.literal), 'about': about}
      else
        _valueOf(each.literal),
  ];

  static Object? _valueOf(String literal) {
    try {
      return jsonDecode(literal);
    } on FormatException {
      return literal;
    }
  }

  // --- catalog ----------------------------------------------------------------

  static const Map<String, Catalog> _names = <String, Catalog>{
    'items': Catalog.items,
    'blocks': Catalog.blocks,
    'entities': Catalog.entities,
    'sounds': Catalog.sounds,
    'particles': Catalog.particles,
    'effects': Catalog.effects,
    'customItems': Catalog.customItems,
    'images': Catalog.images,
    'emoji': Catalog.emoji,
    'worlds': Catalog.worlds,
    'gameModes': Catalog.gameModes,
    'dimensions': Catalog.dimensions,
    'damageCauses': Catalog.damageCauses,
  };

  Future<Json> catalog(ToolCall call) async {
    await _files.listsRead();
    final String kind = call.text('kind')!;
    final String query = call.text('query')?.trim() ?? '';
    final String? document = call.text('for');
    final bool words = kind == 'variables' || kind == 'functions';
    if (document != null && !words) {
      throw const Refusal('for goes with variables and functions.');
    }
    final List<Json> found = switch (_names[kind]) {
      final Catalog list => <Json>[
        for (final FoundName each in NameSource(
          _files.session,
          _files.open,
          list,
        ).find(query, limit: _all))
          <String, Object?>{
            'id': each.value,
            'name': ?each.note,
            'about': ?each.detail,
          },
      ],
      null => _matching(query, switch (kind) {
        'animations' => <Json>[
          for (final String id in _files.store.workspaceAnimations.ids)
            <String, Object?>{'id': id, 'inText': '|animation.$id|'},
        ],
        'triggers' => _triggers,
        'functions' => _words(document, calls: true),
        'variables' => <Json>[
          ..._words(document, calls: false),
          for (final String each in stateWords(_files.workspace))
            <String, Object?>{'id': each},
        ],
        'placeholders' => <Json>[
          for (final (String key, Words about) in _lists.placeholders)
            <String, Object?>{'id': key, 'about': about.text},
        ],
        'text' => _text,
        _ => _templates,
      }),
    };
    return <String, Object?>{
      ...paged(found, call.arguments),
      if (words && document == null)
        'note':
            'With for: containerPreview has names of its own, and ${kindVariables.keys.join(', ')} have more.',
      if (found.isEmpty && !_lists.loaded) 'note': 'The lists of the game did not download. Ask the person to reload the page.',
      if (kind == 'customItems' && _lists.customItems.isEmpty) 'note': 'No custom items are here. The person can import what /gloss item export writes.',
    };
  }

  HuiCatalogs get _lists => _files.session.catalogs;

  static List<Json> _matching(String query, List<Json> all) {
    final String needle = query.toLowerCase();
    return <Json>[
      for (final Json each in all)
        if (needle.isEmpty ||
            each.values.any(
              (Object? value) => '$value'.toLowerCase().contains(needle),
            ))
          each,
    ];
  }

  static final List<Json> _triggers = <Json>[
    for (final TriggerKind each in TriggerKind.values)
      <String, Object?>{
        'id': each.key,
        'name': each.label.text,
        if (each.options.isNotEmpty) 'fields': each.options.toList(),
        if (each.args.isNotEmpty)
          'variables': <String>[
            for (final String arg in each.args) 'args.$arg',
          ],
      },
  ];

  List<Json> _words(String? kind, {required bool calls}) => <Json>[
    for (final ExpressionWord each in wordsOfKind(_lists, kind))
      if (each.call == calls)
        <String, Object?>{
          'id': each.name,
          if (each.note case final String note) calls ? 'call' : 'about': note,
        },
  ];

  List<Json> get _text => <Json>[
    for (final TextTag each in textTags)
      <String, Object?>{
        'id': '${each.open}${each.close == null ? '' : 'text${each.close}'}',
        'name': each.label.text,
      },
    for (final String id in _files.store.workspaceAnimations.ids)
      <String, Object?>{'id': '|animation.$id|', 'name': id},
    for (final GlossEmojiEntry each in _files.store.workspaceEmoji.entries)
      if (each.enabled) <String, Object?>{'id': each.token, 'name': each.glyph},
    for (final (String key, Words about) in _lists.placeholders)
      <String, Object?>{'id': key, 'about': about.text},
  ];

  static List<Json> get _templates => <Json>[
    for (final DocumentTypeAdapter type in DocumentTypeRegistry.all)
      for (final DocumentTemplate each in templatesOf(type))
        <String, Object?>{
          'id': each.id,
          'kind': type.kind.name,
          'name': each.name,
          'about': each.description,
        },
  ];
}
