import 'package:mcp_link/mcp_link.dart' show Json;

import 'plugin_fields.dart';

/// Values that the field at [place] could have instead of [now].
List<Object?> otherValues(FieldPlace place, Object? now) {
  final Json schema = place.field.leaf ?? const <String, Object?>{};
  if (place.field.values case final List<Object?> values) {
    return <Object?>[
      for (final Object? value in values)
        if (value != now) value,
    ];
  }
  if (now is Json) {
    return <Object?>[
      for (final MapEntry<String, Object?> each in now.entries)
        for (final Object? other in _freely(each.value))
          <String, Object?>{...now, each.key: other},
    ];
  }
  final Object? type = schema['type'];
  final Set<Object?> types = type is List<Object?>
      ? type.toSet()
      : <Object?>{type};
  if (types.contains('integer') || types.contains('number')) {
    return _numbers(schema, now, isWhole: !types.contains('number'));
  }
  return _words(place, schema, now);
}

/// Other values for one that the schema says nothing about.
List<Object?> _freely(Object? now) => switch (now) {
  final bool it => <Object?>[!it],
  final num it => <Object?>[it * 2 + 1, it / 2],
  final String it => <Object?>['${it}Zq', '#12ab34', 'left'],
  final Json it => <Object?>[
    for (final MapEntry<String, Object?> each in it.entries)
      for (final Object? other in _freely(each.value))
        <String, Object?>{...it, each.key: other},
  ],
  final List<Object?> it when it.isNotEmpty => <Object?>[
    for (final Object? other in _freely(it.first))
      <Object?>[other, ...it.skip(1)],
  ],
  _ => const <Object?>[],
};

List<Object?> _numbers(Json schema, Object? now, {required bool isWhole}) {
  final num least = switch (schema) {
    {'minimum': final num it} => it,
    {'exclusiveMinimum': final num it} => it + (isWhole ? 1 : .001),
    _ => -1e9,
  };
  final num most = schema['maximum'] as num? ?? 1e9;
  final num was = now is num ? now : schema['default'] as num? ?? 1;
  final Set<num> other = <num>{};
  for (num each in <num>[
    was * 2 + 1,
    was / 2,
    was / 10,
    was + .3,
    was + 1,
    was + 5000,
    was - 1,
    least,
    most,
  ]) {
    each = each.clamp(least, most);
    if (each.abs() >= 1e9) continue;
    each = isWhole ? each.round() : each.toDouble();
    if (each != was) other.add(each);
  }
  return other.toList();
}

List<Object?> _words(FieldPlace place, Json schema, Object? now) {
  final String name =
      place.way.lastWhere((Object it) => it is String) as String;
  final RegExp? pattern = switch (schema['pattern']) {
    final String it => RegExp(it, unicode: true),
    _ => null,
  };
  return <Object?>[
    for (final String each in <String>[
      if (const <String>{'when', 'show', 'visible'}.contains(name)) ...<String>[
        'false',
        'true',
      ],
      '#12ab34',
      '#ff12ab34',
      'subject.ping',
      '0 - subject.ping',
      '${now ?? ''}Zq',
      '0.37',
      'minecraft:stone',
      'minecraft:flame',
      'stone',
      'minecraft:gold_block',
      'minecraft:cow',
      'frame.png',
      'd',
      'less',
      '09:15',
      '13:30',
      'Asia/Tokyo',
      'U+2B50;',
    ])
      if (each != now &&
          (pattern == null || pattern.hasMatch(each)) &&
          each.length <= (schema['maxLength'] as int? ?? 1000))
        each,
  ];
}
