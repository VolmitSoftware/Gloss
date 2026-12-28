/// Writes `lib/world/example_set.g.dart` from the documents that the recordings
/// use and from those that Gloss ships.
///
/// ```
/// dart run tool/build_example_set.dart
/// ```
library;

import 'dart:convert';
import 'dart:io';

/// Relative to gloss-web/app.
const String _recorded = '../../src/test/demo/configs';
const String _shipped = '../../src/main/resources/defaults';
const String _previews = '../../src/main/resources/previews';

/// A document of the set: its kind, its file, and the values that it has to
/// have so that it shows without a command.
typedef ExampleSource = ({
  String kind,
  String file,
  Map<String, Object> changed,
});

const Map<String, Object> _same = <String, Object>{};

/// The recordings turn these on by a command.
const Map<String, Object> _shown = <String, Object>{'show': true};
const Map<String, Object> _picked = <String, Object>{'select.when': true};
const Map<String, Object> _runs = <String, Object>{'enabled': true};

const List<ExampleSource> exampleSources = <ExampleSource>[
  (
    kind: 'hologram',
    file: '$_recorded/holograms/showcase.json',
    changed: _shown,
  ),
  (
    kind: 'hologram',
    file: '$_recorded/holograms/particles.json',
    changed: _shown,
  ),
  (kind: 'marker', file: '$_recorded/markers/garden.json', changed: _shown),
  (
    kind: 'scoreboard',
    file: '$_recorded/boards/showcase.json',
    changed: _picked,
  ),
  (
    kind: 'surface',
    file: '$_recorded/surfaces/actionbar.json',
    changed: _picked,
  ),
  (kind: 'surface', file: '$_recorded/surfaces/bossbar.json', changed: _picked),
  (kind: 'surface', file: '$_recorded/surfaces/title.json', changed: _picked),
  (
    kind: 'bubbleStyle',
    file: '$_recorded/bubbles/default.json',
    changed: _same,
  ),
  (kind: 'connections', file: '$_recorded/connections.json', changed: _same),
  (
    kind: 'damageIndicators',
    file: '$_recorded/damage-indicators/default.json',
    changed: _same,
  ),
  (
    kind: 'entityOverlays',
    file: '$_recorded/entity-overlays/default.json',
    changed: _same,
  ),
  (kind: 'motd', file: '$_recorded/motd.json', changed: _same),
  (kind: 'names', file: '$_recorded/names.json', changed: _same),
  (
    kind: 'nameplate',
    file: '$_recorded/nameplates/identity.json',
    changed: _same,
  ),
  (kind: 'nametag', file: '$_recorded/nametags/default.json', changed: _shown),
  (kind: 'nametag', file: '$_recorded/nametags/identity.json', changed: _shown),
  (
    kind: 'inventory',
    file: '$_recorded/inventories/showcase.json',
    changed: _same,
  ),
  (kind: 'menu', file: '$_recorded/menus/showcase.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/catalog.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/book-reading.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/panel-showcase.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/prompt-anvil.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/prompt-chat.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/prompt-sign.json', changed: _same),
  (kind: 'menu', file: '$_recorded/menus/sky-transition.json', changed: _same),
  (kind: 'channel', file: '$_shipped/channels/global.json', changed: _same),
  (kind: 'channel', file: '$_shipped/channels/private.json', changed: _same),
  (kind: 'tablist', file: '$_shipped/tablist/tablist.json', changed: _same),
  (
    kind: 'realDrops',
    file: '$_shipped/real-drops/default.json',
    changed: _same,
  ),
  (kind: 'behavior', file: '$_shipped/behaviors/welcome.json', changed: _runs),
  (kind: 'containerPreview', file: '$_previews/chest.json', changed: _same),
  (kind: 'containerPreview', file: '$_previews/furnace.json', changed: _same),
  (
    kind: 'containerPreview',
    file: '$_previews/brewing_stand.json',
    changed: _same,
  ),
  (kind: 'containerPreview', file: '$_previews/beehive.json', changed: _same),
  (
    kind: 'animation',
    file: '$_shipped/animations/scanner.json',
    changed: _same,
  ),
];

/// A flow map with its panel. The recordings make theirs by a command.
const Map<String, Object?> _panel = <String, Object?>{
  'schemaVersion': 2,
  'view': 'canvas',
  'runtimeBoardId': 'garden-demo',
  'runtimeBoard': <String, Object?>{
    'schemaVersion': 3,
    'id': 'garden-demo',
    'uuid': '6f6c1f0e-3f0a-4c55-9d6e-0f5a2f1c7b11',
    'revision': 1,
    'rootMenuId': 'panel-showcase',
    'transform': <String, Object?>{
      'worldKey': 'minecraft:overworld',
      'worldUuid': '00000000-0000-0000-0000-000000000000',
      'x': -2.9,
      'y': 74.6,
      'z': 8.5,
      'yaw': 152,
      'pitch': 0,
      'roll': 0,
      'scale': 1,
    },
    'follow': <String, Object?>{
      'mode': 'none',
      'targetPlayerUuid': null,
      'rotation': 'fixed',
    },
    'visibility': <String, Object?>{
      'mode': 'public',
      'viewPermission': null,
      'interactPermission': null,
      'viewRange': 48,
      'interactionRange': 12,
    },
    'show': true,
  },
};

String nameOf(ExampleSource source) =>
    source.file.split('/').last.replaceAll('.json', '');

/// The file with the values that the set changes.
String textOf(ExampleSource source) {
  final Object? json = jsonDecode(File(source.file).readAsStringSync());
  for (final MapEntry<String, Object> change in source.changed.entries) {
    final List<String> path = change.key.split('.');
    Object? at = json;
    for (final String step in path.take(path.length - 1)) {
      at = (at! as Map<String, Object?>)[step];
    }
    (at! as Map<String, Object?>)[path.last] = change.value;
  }
  return const JsonEncoder.withIndent('  ').convert(json);
}

String exampleSetSource() {
  final StringBuffer out = StringBuffer()
    ..writeln('// Written by `tool/build_example_set.dart`.')
    ..writeln()
    ..writeln("part of 'example_set.dart';")
    ..writeln()
    ..writeln('const List<ExampleDocument> _documents = <ExampleDocument>[');
  for (final ExampleSource source in exampleSources) {
    out
      ..writeln("  ('${source.kind}', '${nameOf(source)}', r'''")
      ..writeln("${textOf(source)}'''),");
  }
  out
    ..writeln("  ('panel', 'garden-demo', r'''")
    ..writeln("${const JsonEncoder.withIndent('  ').convert(_panel)}'''),")
    ..writeln('];');
  return out.toString();
}

void main() =>
    File('lib/world/example_set.g.dart').writeAsStringSync(exampleSetSource());
