import '../config/defaults.dart';
import '../doctype/document_type_registry.dart';
import '../l10n/hui_localizations.dart';
import '../logic/canvas_scene.dart' show huiIsBlockLikeMaterial;
import '../logic/gloss_text.dart' show GlossEmojiEntry;
import '../model/gloss_motd.dart' show glossMotdLinkTypes;
import '../model/hui_icons.dart';
import '../property/json_path.dart';
import '../services/catalogs.dart';
import '../services/image_library.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/workspace.dart';
import 'catalog.dart';
import 'game_names.dart';

/// One name of a list, as the file writes it.
final class FoundName {
  const FoundName(this.value, {this.note, this.detail, this.picture});

  final String value;

  /// Another name for it, such as the title behind an id.
  final String? note;

  /// A word about it, such as its kind.
  final String? detail;

  /// A shipped file or a data address.
  final String? picture;
}

/// How a file writes the names of the game: `stone` with the namespace that
/// somebody typed, `stone` always without one, `minecraft:stone` or `STONE`.
enum NameForm { plain, bare, spaced, upper }

/// Answers what stands in a [Catalog], out of the shipped lists, the open
/// workspace and the sample.
final class NameSource {
  const NameSource(
    this.session,
    this.workspace,
    this.catalog, {
    this.form,
    this.provider,
  });

  final EditorSession session;
  final OpenWorkspace workspace;
  final Catalog catalog;

  /// Null writes the names as most files do.
  final NameForm? form;

  /// The plugin that a custom item has to come from.
  final String? provider;

  HuiCatalogs get _lists => session.catalogs;

  /// Whether nobody can know all the names, so that what was typed comes
  /// before what was found.
  bool get isOpen => switch (catalog) {
    Catalog.worlds ||
    Catalog.players ||
    Catalog.permissions ||
    Catalog.hostnames ||
    Catalog.servers => true,
    _ => false,
  };

  /// Whether the names are still on their way.
  bool get isLoading =>
      !_lists.loaded &&
      switch (catalog) {
        Catalog.items ||
        Catalog.blocks ||
        Catalog.materials ||
        Catalog.sounds ||
        Catalog.emoji => true,
        _ => false,
      };

  bool get hasPictures => switch (catalog) {
    Catalog.items ||
    Catalog.blocks ||
    Catalog.materials ||
    Catalog.entities ||
    Catalog.customItems ||
    Catalog.images => true,
    _ => false,
  };

  NameForm? get _form =>
      form ??
      switch (catalog) {
        Catalog.items || Catalog.effects => NameForm.plain,
        Catalog.sounds ||
        Catalog.gameModes ||
        Catalog.dimensions ||
        Catalog.damageCauses => NameForm.bare,
        Catalog.blocks ||
        Catalog.entities ||
        Catalog.particles => NameForm.spaced,
        Catalog.materials => NameForm.upper,
        _ => null,
      };

  /// How the file writes what somebody typed.
  String write(String typed) {
    final String text = typed.trim();
    final NameForm? form = _form;
    if (form == null || text.isEmpty) return text;
    final String name = text.toLowerCase().replaceAll(' ', '_');
    return switch (form) {
      NameForm.plain => name,
      NameForm.bare => name.replaceFirst('minecraft:', ''),
      NameForm.spaced => name.contains(':') ? name : 'minecraft:$name',
      NameForm.upper => name.replaceFirst('minecraft:', '').toUpperCase(),
    };
  }

  static String _bare(String name) {
    final String lower = name.trim().toLowerCase().replaceAll(' ', '_');
    return lower.startsWith('minecraft:') ? lower.substring(10) : lower;
  }

  /// The names that go with [query], the best ones first. An empty one
  /// answers the start of the list.
  List<FoundName> find(String query, {int limit = 60}) => switch (catalog) {
    Catalog.items || Catalog.materials => _named(
      _rank(_lists.materialKeys, _bare(query), limit),
      _materialPicture,
    ),
    Catalog.blocks => _named(
      _rank(_blocksOf(_lists), _bare(query), limit),
      _materialPicture,
    ),
    Catalog.entities => _named(
      _rank(_entities, _bare(query), limit),
      _entityPicture,
    ),
    Catalog.sounds => _named(_rank(_lists.sounds, _bare(query), limit), null),
    Catalog.particles => _named(
      // The three that layers use most lead the list.
      _rank(
        <String>{'dust', 'trail', 'soul', ...particleNames},
        _bare(query),
        limit,
      ),
      null,
    ),
    Catalog.effects => _named(_rank(effectNames, _bare(query), limit), null),
    Catalog.gameModes => _named(
      _rank(gameModeNames, _bare(query), limit),
      null,
    ),
    Catalog.dimensions => _named(
      _rank(dimensionNames, _bare(query), limit),
      null,
    ),
    Catalog.damageCauses => _named(
      _rank(damageCauseNames, _bare(query), limit),
      null,
    ),
    Catalog.customItems => <FoundName>[
      for (final CustomItemEntry entry in _lists.customItems.search(
        query,
        provider: provider,
        limit: limit,
      ))
        FoundName(
          entry.id,
          note: entry.name,
          detail: provider == null || provider == huiAutoItemProvider
              ? _providerName(entry.provider)
              : null,
          picture: entry.material == null
              ? null
              : _materialPicture(entry.material!),
        ),
    ],
    Catalog.emoji => <FoundName>[
      for (final GlossEmojiEntry entry in _emoji(query, limit))
        FoundName(
          entry.id,
          note: entry.trigger.isEmpty ? null : entry.trigger,
          detail: entry.glyph,
        ),
    ],
    Catalog.menus => _documents(
      query,
      limit,
      (WorkspaceDoc doc) => doc.kind == DocumentTypes.menu.kind,
    ),
    Catalog.glyphs => _documents(
      query,
      limit,
      (WorkspaceDoc doc) => doc.kind == DocumentTypes.glyph.kind,
    ),
    Catalog.documents => _documents(
      query,
      limit,
      (WorkspaceDoc doc) => true,
      kinds: true,
    ),
    Catalog.animations => _plain(
      workspace.store.workspaceAnimations.ids,
      query,
      limit,
    ),
    Catalog.images => <FoundName>[
      for (final StoredImage image in _ranked(
        workspace.images.images,
        (StoredImage image) => <String>[image.path.toLowerCase()],
        query.trim().toLowerCase(),
        limit,
      ))
        FoundName(
          image.path,
          detail: '${image.width} x ${image.height}',
          picture: image.dataUri,
        ),
    ],
    Catalog.providers => <FoundName>[
      for (final String id in <String>{
        huiAutoItemProvider,
        ...huiCustomItemProviders,
        ..._lists.customItems.providers,
      })
        if (id.contains(query.trim().toLowerCase()) ||
            _providerName(id)
                .toLowerCase()
                .contains(query.trim().toLowerCase()))
          FoundName(id, note: _providerName(id)),
    ],
    Catalog.flags => _plain(
      const <String>['darken_sky', 'play_boss_music', 'create_fog'],
      query,
      limit,
    ),
    Catalog.linkTypes => _plain(glossMotdLinkTypes, query, limit),
    Catalog.worlds => _plain(
      <String>{session.sample.world, ...worldNames},
      query,
      limit,
    ),
    Catalog.players => _plain(<String>[session.sample.name], query, limit),
    Catalog.permissions => _plain(session.sample.permissions, query, limit),
    Catalog.actions => _plain(
      switch (workspace.document.read(const JsonPath('actions'))) {
        final Map<String, Object?> actions => actions.keys,
        _ => const <String>[],
      },
      query,
      limit,
    ),
    Catalog.components => _plain(
      <String>[
        if (workspace.document.read(const JsonPath('components'))
            case final List<Object?> components)
          for (final Object? component in components)
            if (component case {'id': final String id}) id,
      ],
      query,
      limit,
    ),
    Catalog.hostnames || Catalog.servers => const <FoundName>[],
  };

  /// Whether [value] is a name of the list. An open list and one that is
  /// still loading know every name.
  bool knows(String value) {
    if (isOpen || isLoading) return true;
    final String bare = _bare(value);
    return switch (catalog) {
      Catalog.items || Catalog.materials => _lists.materialKeys.contains(bare),
      Catalog.blocks =>
        _lists.materialKeys.contains(bare) && huiIsBlockLikeMaterial(bare),
      Catalog.sounds => _lists.sounds.contains(bare),
      Catalog.customItems => _lists.customItems.contains(
        provider ?? huiAutoItemProvider,
        value,
      ),
      Catalog.images => workspace.images.byPath(value) != null,
      Catalog.emoji => workspace.store.workspaceEmoji.entries.any(
        (GlossEmojiEntry entry) => entry.id == value,
      ),
      // The name itself comes before every other one that has it inside.
      _ => find(value).any((FoundName name) => name.value == write(value)),
    };
  }

  /// The picture of [value], or null when it has none.
  String? pictureOf(String value) => switch (catalog) {
    Catalog.items ||
    Catalog.blocks ||
    Catalog.materials => _materialPicture(_bare(value)),
    Catalog.entities => _entityPicture(_bare(value)),
    Catalog.customItems => switch (_lists.customItems.entry(
      provider ?? huiAutoItemProvider,
      value,
    )) {
      CustomItemEntry(:final String material) => _materialPicture(material),
      _ => null,
    },
    Catalog.images => workspace.images.byPath(value)?.dataUri,
    _ => null,
  };

  String? _materialPicture(String key) => _lists.textureFor(_bare(key));

  String? _entityPicture(String key) => _lists.entityTextureFor(key);

  List<FoundName> _named(
    Iterable<String> names,
    String? Function(String key)? picture,
  ) => <FoundName>[
    for (final String name in names)
      FoundName(write(name), picture: picture?.call(_bare(name))),
  ];

  static List<FoundName> _plain(
    Iterable<String> names,
    String query,
    int limit,
  ) => <FoundName>[
    for (final String name in _rank(names, query.trim().toLowerCase(), limit))
      FoundName(name),
  ];

  List<FoundName> _documents(
    String query,
    int limit,
    bool Function(WorkspaceDoc doc) takes, {
    bool kinds = false,
  }) {
    final List<WorkspaceDoc> found = _ranked(
      <WorkspaceDoc>[
        for (final WorkspaceDoc doc in workspace.workspace.docs)
          if (doc.runtimeId != null && takes(doc)) doc,
      ],
      (WorkspaceDoc doc) => <String>[
        doc.runtimeId!.toLowerCase(),
        doc.title.toLowerCase(),
      ],
      query.trim().toLowerCase(),
      limit,
    );
    return <FoundName>[
      for (final WorkspaceDoc doc in found)
        FoundName(
          doc.runtimeId!,
          note: doc.title == doc.runtimeId ? null : doc.title,
          detail: kinds ? DocumentTypeRegistry.of(doc.kind).noun : null,
        ),
    ];
  }

  List<GlossEmojiEntry> _emoji(String query, int limit) => _ranked(
    workspace.store.workspaceEmoji.entries,
    (GlossEmojiEntry entry) => <String>[
      entry.id.toLowerCase(),
      entry.trigger.toLowerCase(),
    ],
    query.trim().toLowerCase(),
    limit,
  );

  static String _providerName(String id) => id == huiAutoItemProvider
      ? huiText('Auto-detect')
      : huiItemProviderInfo[id]?.label ??
            huiText('{provider} (unknown)', <String, Object?>{'provider': id});

  static final List<String> _entities = <String>[
    ...huiSpawnableLivingEntityTypes,
    ...containerEntityNames,
  ];

  static final Expando<List<String>> _blocks = Expando<List<String>>();

  static List<String> _blocksOf(HuiCatalogs lists) =>
      _blocks[lists] ??= <String>[
        for (final MaterialEntry entry in lists.materials)
          if (huiIsBlockLikeMaterial(entry.key)) entry.key,
      ];

  static List<String> _rank(Iterable<String> names, String needle, int limit) =>
      _ranked(names, (String name) => <String>[_bare(name)], needle, limit);

  /// What is called [needle], then what starts with it, then what has it
  /// inside, then what has each of its words somewhere. The first name of
  /// [namesOf] is the one that the file writes.
  static List<T> _ranked<T>(
    Iterable<T> all,
    List<String> Function(T one) namesOf,
    String needle,
    int limit,
  ) {
    if (needle.isEmpty) return all.take(limit).toList();
    final List<String> words = needle
        .split(RegExp('[ _.]+'))
        .where((String word) => word.isNotEmpty)
        .toList();
    final List<T> exact = <T>[];
    final List<T> first = <T>[];
    final List<T> inside = <T>[];
    final List<T> loose = <T>[];
    for (final T one in all) {
      final List<String> names = namesOf(one);
      if (names.first == needle) {
        exact.add(one);
      } else if (names.any((String name) => name.startsWith(needle))) {
        first.add(one);
      } else if (names.any((String name) => name.contains(needle))) {
        inside.add(one);
      } else if (words.isNotEmpty &&
          names.any((String name) => words.every(name.contains))) {
        loose.add(one);
      }
    }
    return <T>[...exact, ...first, ...inside, ...loose].take(limit).toList();
  }
}
