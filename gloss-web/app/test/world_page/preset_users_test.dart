import 'package:gloss_editor/kinds/presets/preset_document.dart';
import 'package:gloss_editor/kinds/presets/preset_users.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:test/test.dart';

import 'world_fixture.dart';

void main() {
  final Workspace workspace = storeOf(<ExampleDocument>[
    ('hologram', 'west', '{"preset":"sign"}'),
    ('hologram', 'east', '{"preset":"small"}'),
    ('hologram', 'plain', '{}'),
    ('scoreboard', 'lobby', '{"preset":"sign"}'),
  ]).workspace;
  const Map<String, Object?> catalog = <String, Object?>{
    'defaults': <String, Object?>{'boards': <String, Object?>{}},
    'presets': <String, Object?>{
      'holograms': <String, Object?>{
        'unused': <String, Object?>{},
        'sign': <String, Object?>{},
        'small': <String, Object?>{'extends': 'sign'},
      },
    },
  };
  final PresetUsers users = PresetUsers(workspace, catalog);
  List<String?> named(PresetPlace place) => <String?>[
    for (final WorkspaceDoc it in users.of(place)) it.runtimeId,
  ];

  test('should find who uses a preset, also through another one', () {
    expect(named((collection: 'holograms', name: 'sign')), <String>[
      'east',
      'west',
    ]);
    expect(named((collection: 'holograms', name: 'small')), <String>['east']);
    expect(named((collection: 'holograms', name: 'unused')), isEmpty);
  });

  test('should take every document of the kind for default values', () {
    expect(named((collection: 'holograms', name: null)), hasLength(3));
  });

  test('should begin with the first preset that is used', () {
    expect(users.first, (collection: 'holograms', name: 'sign'));
    expect(
      PresetUsers(workspace, const <String, Object?>{
        'defaults': <String, Object?>{'boards': <String, Object?>{}},
      }).first,
      (collection: 'boards', name: null),
    );
    expect(PresetUsers(workspace, const <String, Object?>{}).first, isNull);
  });
}
