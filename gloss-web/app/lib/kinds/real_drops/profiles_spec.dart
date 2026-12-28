import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../property/json_path.dart';
import '../../property/looks.dart' show freeName;
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import 'clips_spec.dart';
import 'glow_rows.dart';

/// The animation profiles of a presentation and the values per material that
/// their keyframes can take. Every look has its own.
abstract final class Profiles {
  static const JsonPath _enabled = JsonPath('presentation.animation.enabled');
  static const JsonPath _profiles = JsonPath('presentation.animation.profiles');
  static const JsonPath _maps = JsonPath(
    'presentation.animation.materialProperties',
  );

  static final List<PartGroup> parts = <PartGroup>[
    PartGroup(
      id: 'profiles',
      label: const Words('Animation profiles'),
      list: _profiles,
      page: (PropertyContext _) => _profile,
      line: (PropertyContext part) => PartLine(
        partName(part),
        note: switch (part.value(const JsonPath('materials'))) {
          final List<Object?> materials => materials.join(', '),
          _ => null,
        },
      ),
      add: <PartAdd>[
        const PartAdd(
          Words('Profile'),
          make: _newProfile,
          icon: ArcaneIcon.film,
        ),
        const PartAdd.by(
          Words('Float and release'),
          run: _addHover,
          icon: ArcaneIcon.arrowUpFromLine,
        ),
      ],
    ),
    PartGroup(
      id: 'property-maps',
      label: const Words('Property maps'),
      list: _maps,
      ordered: false,
      page: (PropertyContext _) => _map,
      add: <PartAdd>[
        PartAdd(
          const Words('Property map'),
          make: (PropertyContext _) => const <String, Object?>{
            '*': <String, Object?>{},
          },
          name: (PropertyContext holder) =>
              freeName('properties', switch (holder.value(_maps)) {
                final Map<String, Object?> maps => maps.keys.toSet(),
                _ => <String>{},
              }),
          icon: ArcaneIcon.palette,
        ),
      ],
    ),
  ];

  static final PageSpec _profile = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'profile',
      label: Words('Profile'),
      open: true,
      rows: <RowSpec>[
        NameRow.id(),
        NamesRow(
          JsonPath('materials'),
          Words('Materials'),
          catalog: Catalog.materials,
        ),
        NumberRow(
          JsonPath('priority'),
          Words('Priority'),
          rule: NumberRule(min: -10000, max: 10000, whole: true),
          advanced: true,
        ),
      ],
    ),
    GroupSpec(
      id: 'clips',
      label: const Words('Clips'),
      open: true,
      count: Clips.path,
      rows: <RowSpec>[Clips.row],
    ),
  ]);

  static const PageSpec _map = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'map',
      label: Words('Property map'),
      open: true,
      rows: <RowSpec>[NameRow.key(rename: _renameMap)],
    ),
    GroupSpec(
      id: 'materials',
      label: Words('Materials'),
      open: true,
      rows: <RowSpec>[
        MapRows(
          JsonPath.document,
          Words('Materials'),
          names: MapNames.material,
          value: _materialRow,
        ),
      ],
    ),
  ]);

  static RowSpec _materialRow(JsonPath path) =>
      MaterialPropertiesRow(path, null);

  static List<Object?> _listOf(PropertyContext holder) =>
      switch (holder.value(_profiles)) {
        final List<Object?> list => list,
        _ => const <Object?>[],
      };

  static String _freeId(PropertyContext holder, String wanted) =>
      freeName(wanted, <String>{
        for (final Object? profile in _listOf(holder))
          if (profile case {'id': final String id}) id,
      });

  static Object? _newProfile(PropertyContext holder) => <String, Object?>{
    'id': _freeId(holder, 'profile'),
    'priority': 0,
    'materials': <Object?>['*'],
    'clips': <Object?>[],
  };

  /// A drop that rises, hangs, turns and falls. It switches the animation on,
  /// because it is there to be seen.
  static String? _addHover(PropertyContext holder) {
    final String id = _freeId(holder, 'hover-showcase');
    final String? problem = holder.document.writeAll(<JsonPath, Object?>{
      holder.root.join(_enabled): true,
      holder.root.join(_profiles): <Object?>[
        ..._listOf(holder),
        <String, Object?>{
          'id': id,
          'priority': 100,
          'materials': <Object?>['*'],
          'clips': <Object?>[
            <String, Object?>{
              'trigger': 'SPAWN',
              'durationTicks': 60,
              'loop': false,
              'tracks': <Object?>[
                for (final String axis in const <String>['X', 'Y', 'Z'])
                  _track('SCALE_$axis', 'MULTIPLY', const <_Frame>[
                    (0, 4, 'LINEAR'),
                    (6, .15, 'EASE_IN'),
                    (12, 4, 'BACK_OUT'),
                    (20, 1, 'EASE_OUT'),
                  ]),
                _track('OFFSET_Y', 'ADD', const <_Frame>[
                  (0, 0, 'LINEAR'),
                  (8, 2, 'EASE_OUT'),
                  (36, 2, 'HOLD'),
                  (60, 0, 'EASE_IN'),
                ]),
                _track('PHYSICS', 'REPLACE', const <_Frame>[
                  (0, 0, 'HOLD'),
                  (36, 0, 'HOLD'),
                  (37, 1, 'LINEAR'),
                ]),
                for (final (String axis, num turn) in const <(String, num)>[
                  ('X', 1080),
                  ('Y', 1440),
                ])
                  _track('ROTATION_$axis', 'ADD', <_Frame>[
                    const (0, 0, 'LINEAR'),
                    (60, turn, 'EASE_IN_OUT'),
                  ]),
              ],
            },
          ],
        },
      ],
    }, step: 'add hover release sequence');
    if (problem == null) return id;
    holder.session.messages.problem(problem);
    return null;
  }

  static Map<String, Object?> _track(
    String target,
    String blend,
    List<_Frame> frames,
  ) => <String, Object?>{
    'target': target,
    'blend': blend,
    'keyframes': <Object?>[
      for (final (num tick, num value, String easing) in frames)
        <String, Object?>{'tick': tick, 'value': value, 'easing': easing},
    ],
  };

  /// The keyframes that take their value from the map follow its new name.
  static String? _renameMap(PropertyContext part, String from, String to) {
    final JsonPath animation = part.root.parent!.parent!;
    Object? renamed(Object? value, String? key) => switch (value) {
      final Map<String, Object?> map => <String, Object?>{
        for (final MapEntry<String, Object?> entry in map.entries)
          key == 'materialProperties' && entry.key == from
              ? to
              : entry.key: entry.key == 'materialMap' && entry.value == from
              ? to
              : renamed(entry.value, entry.key),
      },
      final List<Object?> list => <Object?>[
        for (final Object? entry in list) renamed(entry, null),
      ],
      _ => value,
    };
    return part.document.write(
      animation,
      renamed(part.document.read(animation), null),
      step: 'rename property map',
    );
  }
}

typedef _Frame = (num tick, num value, String easing);
