import 'dart:convert';

import 'package:gloss_editor/kinds/flow_map/world_panel.dart'
    show worldPanelPart;
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/mcp/stage_copy.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart' show PartRef;
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/services/catalogs.dart';
import 'package:gloss_editor/services/image_library.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:mcp_link/mcp_link.dart' show Json;

import 'package:image/image.dart' as img;

import '../support/language_filters.dart';
import '../support/memory_host.dart';
import '../support/pack_models.dart';
import '../support/screen_driver.dart';
import 'documents/documents.dart';
import 'other_values.dart';
import 'plugin_fields.dart';
import 'read_images.dart';
import 'schemas.dart';
import 'situations.dart';
import 'stage_print.dart';

const int _few = 2;

/// Finds the fields of a kind that change nothing in its picture.
final class SeenFields {
  SeenFields._(this.screen);

  /// The editor with the example set and all of `documents/`, or with
  /// [documents] alone.
  static Future<SeenFields> open([List<CoverageDocument>? documents]) async {
    final MemoryHost host = MemoryHost(
      pictures: MemoryPictures(hasAll: true),
      filters: const LanguageFilters(),
      images: const ReadImages(),
    );
    host.world.models = await packModels();
    await HudPack.of(host).readAll();
    host.storage.setItem(HuiCustomItemCatalog.storageKey, _customItems);
    final Workspace workspace = await Workspace.open(
      repository: host.openWorkspaces(),
    );
    ExampleSet.addTo(workspace, <ExampleDocument>[
      for (final (WorkspaceDocKind kind, String name, Json file)
          in documents ?? coverageDocuments)
        (kind.name, name, jsonEncode(_filled(kind, file))),
      if (documents == null) ...ExampleSet.documents,
    ]);
    await workspace.writesSettled;
    workspace.dispose();
    final SeenFields seen = SeenFields._(await ScreenDriver.open(host: host));
    await seen.screen.until(
      () => seen.screen.session.catalogs.customItems.items.isNotEmpty,
    );
    seen.screen.session.open!.images.replaceAll(<StoredImage>[
      for (final (int index, String name) in const <String>[
        'coin.png',
        'frame.png',
      ].indexed)
        StoredImage(path: name, dataUri: _pixels(index), width: 9, height: 8),
    ]);
    return seen;
  }

  /// The one of `documents/`, and one for each name that `otherValues` tries.
  static final String _customItems = jsonEncode(<String, Object?>{
    'items': <Object?>[
      for (final (String provider, String id, String material)
          in const <(String, String, String)>[
            ('nexo', 'ruby', 'minecraft:emerald'),
            ('nexo', 'less', 'minecraft:diamond'),
            ('less', 'ruby', 'minecraft:redstone'),
          ])
        <String, Object?>{'provider': provider, 'id': id, 'material': material},
    ],
  });

  static String _pixels(int shade) {
    final img.Image picture = img.Image(width: 9, height: 8)
      ..clear(img.ColorRgb8(200 - shade * 90, 160, 20));
    return 'data:image/png;base64,${base64Encode(img.encodePng(picture))}';
  }

  /// The numbers every file begins with stand in the schema.
  static Json _filled(WorkspaceDocKind kind, Json file) => <String, Object?>{
    'schemaVersion': ?PluginFields.versionOf(
      schemas.entries
          .firstWhere(
            (MapEntry<String, WorkspaceDocKind> it) => it.value == kind,
          )
          .key,
    ),
    'revision': 1,
    ...file,
  };

  final ScreenDriver screen;

  /// What the stage of the document [name] draws.
  Future<String> print(WorkspaceDocKind kind, String name) async {
    final StageCopy copy = await _copy(
      screen.session.open!.workspace.docs.firstWhere(
        (WorkspaceDoc it) => it.kind == kind && it.title == name,
      ),
      inPlay: false,
    );
    if (kind == WorkspaceDocKind.panel) {
      copy.page.run(() => copy.session.ui.openPart(worldPanelPart));
    }
    copy.session.playback.showAt(900);
    try {
      return stagePrint(copy);
    } finally {
      copy.close();
    }
  }

  Future<StageCopy> _copy(WorkspaceDoc document, {required bool inPlay}) async {
    final StageCopy copy = StageCopy(
      screen.session,
      document,
      width: 960,
      height: 720,
      inPlay: inPlay,
    );
    // Fonts and pictures come after the first look.
    copy.layers();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return copy;
  }

  /// The fields, and the single values of a field with few, that no document
  /// of [kind] shows. What is [known] to show nothing is not tried.
  Future<Set<String>> unseen(
    WorkspaceDocKind kind,
    PluginFields fields,
    List<Situation> situations, {
    bool Function(String field)? known,
  }) async {
    final Set<String> open = <String>{
      for (final PluginField field in fields.byPath.values)
        ...switch (field.values) {
          final List<Object?> values => <String>[
            for (final Object? value in values) '${field.path}=$value',
          ],
          null => <String>[field.path],
        },
    };
    if (known != null) open.removeWhere(known);
    // A small document is drawn many times faster than a large one.
    final List<WorkspaceDoc> documents =
        <WorkspaceDoc>[
          for (final WorkspaceDoc it in screen.session.open!.workspace.docs)
            if (it.kind == kind) it,
        ]..sort(
          (WorkspaceDoc a, WorkspaceDoc b) =>
              a.json.length.compareTo(b.json.length),
        );
    // The same field stands in many places, and where a few show nothing the
    // rest seldom do. What is left then is tried in all of them, and where no
    // document says it.
    for (final (int most, Situation situation) in <(int, Situation)>[
      for (final Situation situation in situations) (_few, situation),
      for (final Situation situation in situations) (1 << 30, situation),
    ]) {
      for (final WorkspaceDoc document in documents) {
        if (open.isEmpty) return open;
        final StageCopy copy = await _copy(document, inPlay: situation.inPlay);
        if (situation.first?.call(copy) ?? true) {
          if (situation.first != null) arrive(copy);
          _Search(kind, copy, fields, open, most, situation.each).run();
        }
        copy.close();
      }
    }
    // Another type is no change that a valid file can make alone.
    open.removeWhere(
      (String it) => fields.byPath.keys.any(
        (String path) =>
            path.startsWith(_chosen(it)) &&
            !open.contains(path) &&
            known?.call(path) != true,
      ),
    );
    return open;
  }

  /// `.icon<item>.` for `.icon.type=item`: what only this choice has.
  static String _chosen(String field) => field.replaceFirstMapped(
    RegExp(r'\.(?:type|mode|trigger)=([^=]*)$'),
    (Match it) => '<${it[1]}>.',
  );
}

/// Changes one field after the other in the document of a stage.
final class _Search {
  _Search(this.kind, this.copy, this.fields, this.open, this.most, this.each)
    : _from = copy.session.playback.ms;

  final WorkspaceDocKind kind;

  final StageCopy copy;
  final PluginFields fields;
  final void Function(StageCopy copy)? each;

  /// What is still to be seen.
  final Set<String> open;

  /// How many places of a field may show nothing before the rest is left out,
  /// and with [_few] there are fewer moments too.
  final int most;
  final Map<String, int> _failed = <String, int>{};

  late final EditorStore _store = copy.session.open!.store;
  final int _from;
  late final String _text = jsonEncode(_store.authoredJson);
  Json get _fresh => jsonDecode(_text) as Json;

  /// The looks of the document as it is, before and after a change that shows
  /// nothing: some stages begin again with every change.
  List<List<String>> _usual = const <List<String>>[];

  /// The last ones have a bubble on its way out.
  static const List<int> _allMoments = <int>[0, 350, 900, 2100, 4600];
  static const List<int> _twoMoments = <int>[0, 900];
  List<int> _moments = _allMoments;

  /// The stage at a few moments.
  Iterable<String> _look() sync* {
    copy.page.run(() => each?.call(copy));
    for (final int moment in _moments) {
      copy.session.playback.showAt(_from + moment);
      yield stagePrint(copy);
    }
  }

  /// A person who changes a field has the page of its part open, or that of
  /// the document.
  void run() {
    final Map<PartRef, List<FieldPlace>> parts = <PartRef, List<FieldPlace>>{};
    final String? base = inside[kind];
    final List<FieldPlace> all = base == null
        ? fields.placesIn(_fresh)
        : <FieldPlace>[
            for (final FieldPlace place in fields.placesIn(
              _fresh[base]! as Json,
            ))
              (field: place.field, way: <Object>[base, ...place.way]),
          ];
    for (final FieldPlace place in all) {
      final PartRef part =
          copy.session.parts?.partAt(JsonPath.of(place.way)).ref ??
          PartRef.document;
      if (part != PartRef.document) {
        (parts[part] ??= <FieldPlace>[]).add(place);
      }
    }
    for (final (PartRef part, List<FieldPlace> places)
        in <(PartRef, List<FieldPlace>)>[
          (PartRef.document, all),
          for (final MapEntry<PartRef, List<FieldPlace>> each in parts.entries)
            (each.key, each.value),
        ]) {
      if (!places.any(_isOpen)) continue;
      copy.page.run(() => copy.session.ui.openPart(part));
      // Something may only settle with the first picture.
      _moments = most == _few ? _twoMoments : _allMoments;
      _look().toList();
      if (_look().toSet().length == 1) _moments = _twoMoments;
      _learn();
      places.forEach(_try);
    }
  }

  void _learn() {
    final List<String> before = _look().toList();
    for (final Json each in <Json>[
      <String, Object?>{..._fresh, 'revision': 7},
      _fresh,
    ]) {
      copy.page.run(() => _store.writeAuthored('nothing', each, step: true));
    }
    _usual = <List<String>>[before, _look().toList()];
  }

  bool _isOpen(FieldPlace place) => switch (place.field.values) {
    final List<Object?> values => values.any(
      (Object? value) => open.contains('${place.field.path}=$value'),
    ),
    null => open.contains(place.field.path),
  };

  void _try(FieldPlace place) {
    if (!_isOpen(place)) return;
    final String path = place.field.path;
    if ((_failed[path] ?? 0) >= most) return;
    if (most == _few && _read(_fresh, place.way) == null) return;
    final int before = open.length;
    _search(place);
    if (open.length == before) _failed[path] = (_failed[path] ?? 0) + 1;
  }

  void _search(FieldPlace place) {
    final String path = place.field.path;
    final Object? now = _read(_fresh, place.way);
    if (place.field.values case final List<Object?> values) {
      // The value it has is seen when another one is.
      for (final Object? value in values.where((Object? it) => it != now)) {
        if ((open.contains('$path=$value') || open.contains('$path=$now')) &&
            _shows(place.way, value)) {
          open
            ..remove('$path=$value')
            ..remove('$path=$now');
        }
      }
      return;
    }
    final bool isSeen = place.field.leaf != null
        ? otherValues(place, now).any((Object? it) => _shows(place.way, it))
        : place.field
              .placesIn(now, place.way)
              .any(
                (FieldPlace inner) => otherValues(
                  inner,
                  _read(_fresh, inner.way),
                ).any((Object? it) => _shows(inner.way, it)),
              );
    if (isSeen) open.remove(path);
  }

  /// Whether a valid document with [value] at [way] gives another picture.
  bool _shows(List<Object> way, Object? value, {bool again = false}) {
    final Json next = _fresh;
    if (!_put(next, way, value)) return false;
    String? refused;
    copy.page.run(
      () => refused = _store.writeAuthored('change', next, step: true),
    );
    if (refused != null) return false;
    final bool isValid = !_store.issues.any(
      (HuiIssue it) => it.severity == HuiSeverity.error,
    );
    final bool differs = isValid && _differs();
    copy.page.run(() => _store.writeAuthored('back', _fresh, step: true));
    if (!differs) return false;
    // A picture that came late is no work of the field. It is there when the
    // same is tried again.
    if (!_differs()) return true;
    _learn();
    return !again && _shows(way, value, again: true);
  }

  /// Looks at every moment in any case, because some stages draw the first one
  /// differently when the last one was not reached before it.
  bool _differs() => _look().toList().indexed.any(
    ((int, String) it) =>
        _usual.every((List<String> usual) => it.$2 != usual[it.$1]),
  );

  static Object? _read(Object? node, List<Object> way) {
    for (final Object step in way) {
      node = switch ((node, step)) {
        (final Json map, final String key) => map[key],
        (final List<Object?> list, final int index) when index < list.length =>
          list[index],
        _ => null,
      };
    }
    return node;
  }

  /// False when a list on the way is not there.
  static bool _put(Json document, List<Object> way, Object? value) {
    Object? node = document;
    for (final (int index, Object step) in way.indexed) {
      final bool isLast = index == way.length - 1;
      switch ((node, step)) {
        case (final Json map, final String key):
          if (isLast) {
            map[key] = value;
          } else {
            node = map[key] ??= way[index + 1] is String
                ? <String, Object?>{}
                : null;
          }
        case (final List<Object?> list, final int index)
            when index < list.length:
          if (isLast) {
            list[index] = value;
          } else {
            node = list[index];
          }
        default:
          return false;
      }
    }
    return true;
  }
}
