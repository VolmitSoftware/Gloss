import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import 'entries_row.dart';
import 'glow_rows.dart';

/// The clips of an animation profile, with their tracks and keyframes. Each
/// opens in place, one inside the other.
abstract final class Clips {
  static const JsonPath path = JsonPath('clips');

  static const JsonPath _trigger = JsonPath('trigger');
  static const JsonPath _duration = JsonPath('durationTicks');
  static const JsonPath _loop = JsonPath('loop');
  static const JsonPath _tracks = JsonPath('tracks');
  static const JsonPath _target = JsonPath('target');
  static const JsonPath _blend = JsonPath('blend');
  static const JsonPath _keyframes = JsonPath('keyframes');
  static const JsonPath _tick = JsonPath('tick');
  static const JsonPath _value = JsonPath('value');
  static const JsonPath _easing = JsonPath('easing');
  static const JsonPath _materialMap = JsonPath('materialMap');

  static const List<Choice> triggers = <Choice>[
    ('SPAWN', Words('Spawn')),
    ('AIRBORNE', Words('Airborne')),
    ('REBOUNDING', Words('Rebounding')),
    ('ROLLING', Words('Rolling')),
    ('SLIDING', Words('Sliding')),
    ('SETTLING', Words('Settling')),
    ('SETTLED', Words('Settled')),
    ('SUBMERGED', Words('Submerged')),
    ('FLOATING', Words('Floating')),
    ('IMPACT', Words('Impact')),
    ('BOUNCE', Words('Bounce')),
    ('ENTER_FLUID', Words('Enter fluid')),
    ('EXIT_FLUID', Words('Exit fluid')),
    ('START_ROLL', Words('Start roll')),
    ('SETTLE', Words('Settle')),
    ('WAKE', Words('Wake')),
  ];

  static const List<Choice> targets = <Choice>[
    ('OFFSET_X', Words('Offset X')),
    ('OFFSET_Y', Words('Offset Y')),
    ('OFFSET_Z', Words('Offset Z')),
    ('ROTATION_X', Words('Rotation X')),
    ('ROTATION_Y', Words('Rotation Y')),
    ('ROTATION_Z', Words('Rotation Z')),
    ('SCALE_X', Words('Scale X')),
    ('SCALE_Y', Words('Scale Y')),
    ('SCALE_Z', Words('Scale Z')),
    ('GLOW', Words('Glow')),
    ('VISIBLE', Words('Visible')),
    ('PHYSICS', Words('Physics')),
    ('LIGHT_LEVEL', Words('Light level')),
  ];

  static const Choice _replace = ('REPLACE', Words('Replace'));

  /// How a track meets what is there already. The server takes the first one
  /// of a target only for it.
  static List<Choice> _blendsOf(String target) => switch (target) {
    _ when target.startsWith('SCALE_') => const <Choice>[
      ('MULTIPLY', Words('Multiply')),
      _replace,
    ],
    _ when target.startsWith('OFFSET_') || target.startsWith('ROTATION_') =>
      const <Choice>[('ADD', Words('Add')), _replace],
    _ => const <Choice>[_replace],
  };

  static const List<Choice> easings = <Choice>[
    ('LINEAR', Words('Linear')),
    ('HOLD', Words('Hold')),
    ('EASE_IN', Words('Ease in')),
    ('EASE_OUT', Words('Ease out')),
    ('EASE_IN_OUT', Words('Ease in/out')),
    ('BACK_OUT', Words('Back out')),
  ];

  static final EntriesRow row = EntriesRow(
    path,
    const Words('Clips'),
    entry: 'clip',
    empty: const Words('Nothing here yet'),
    rows: (PropertyContext _) => _clipRows,
    line: (PropertyContext clip) => EntryLine(
      _nameOf(triggers, clip.text(_trigger, 'SPAWN')),
      note: _lengthOf(clip),
    ),
    add: <EntryAdd>[
      EntryAdd(
        const Words('Clip'),
        (PropertyContext _, int _) => const <String, Object?>{
          'trigger': 'SPAWN',
          'durationTicks': 20,
          'loop': false,
          'tracks': <Object?>[],
        },
      ),
    ],
  );

  static final List<RowSpec> _clipRows = <RowSpec>[
    const ChoiceRow(_trigger, Words('Trigger'), options: triggers, menu: true),
    const TimeRow(
      _duration,
      Words('Duration'),
      rule: NumberRule(min: 0, max: 1000000),
    ),
    const SwitchRow(_loop, Words('Loop')),
    EntriesRow(
      _tracks,
      const Words('Tracks'),
      entry: 'track',
      empty: const Words('Nothing here yet'),
      rows: (PropertyContext track) =>
          _trackRows[_targetOf(track)] ?? _trackRows['OFFSET_X']!,
      line: (PropertyContext track) => EntryLine(
        _nameOf(targets, _targetOf(track)),
        note: _nameOf(_blendsOf(_targetOf(track)), _blendOf(track)),
      ),
      add: <EntryAdd>[const EntryAdd(Words('Track'), _newTrack)],
    ),
  ];

  static final Map<String, List<RowSpec>> _trackRows = <String, List<RowSpec>>{
    for (final Choice target in targets)
      '${target.$1}': _rowsFor('${target.$1}'),
  };

  static List<RowSpec> _rowsFor(String target) => <RowSpec>[
    const ChoiceRow(
      _target,
      Words('Target'),
      options: targets,
      menu: true,
      onWrite: _changeTarget,
    ),
    ChoiceRow(_blend, const Words('Blend'), options: _blendsOf(target)),
    EntriesRow(
      _keyframes,
      const Words('Keyframes'),
      entry: 'keyframe',
      empty: const Words('Nothing here yet'),
      rows: (PropertyContext _) => _keyframeRows[target]!,
      line: (PropertyContext keyframe) => EntryLine(
        '${const Words('Tick').text} ${_plain(keyframe, _tick)}',
        note: <String>[
          _valueOf(keyframe, target),
          if (keyframe.text(_easing, 'LINEAR') case final String easing
              when easing != 'LINEAR')
            _nameOf(easings, easing),
        ].join(' · '),
        swatch: target == 'GLOW' ? glowColor(keyframe.value(_value)) : null,
      ),
      add: <EntryAdd>[const EntryAdd(Words('Keyframe'), _newKeyframe)],
    ),
  ];

  static final Map<String, List<RowSpec>> _keyframeRows =
      <String, List<RowSpec>>{
        for (final Choice target in targets)
          '${target.$1}': <RowSpec>[
            const NumberRow(
              _tick,
              Words('Tick'),
              rule: NumberRule(min: 0, max: 1000000),
            ),
            _valueRow('${target.$1}'),
            const ChoiceRow(
              _easing,
              Words('Easing'),
              options: easings,
              menu: true,
            ),
            if (target.$1 == 'GLOW' || target.$1 == 'LIGHT_LEVEL')
              const PropertyMapRow(_materialMap, Words('Material map')),
          ],
      };

  static RowSpec _valueRow(String target) => switch (target) {
    'GLOW' => const GlowRow(_value, Words('Value')),
    // A track that eases between them counts as on from the middle.
    'VISIBLE' || 'PHYSICS' => const ChoiceRow(
      _value,
      Words('Value'),
      options: <Choice>[(1, Words('On')), (0, Words('Off'))],
    ),
    'LIGHT_LEVEL' => const NumberRow(
      _value,
      Words('Value'),
      rule: NumberRule(min: 0, max: 15),
    ),
    _ when target.startsWith('ROTATION_') => const NumberRow(
      _value,
      Words('Value'),
      rule: NumberRule(step: 15),
    ),
    _ => const NumberRow(_value, Words('Value'), rule: NumberRule(step: .1)),
  };

  static String _valueOf(PropertyContext keyframe, String target) {
    final Object? value = keyframe.value(_value);
    return switch ((target, value)) {
      ('GLOW', _) => glowText(value),
      ('VISIBLE' || 'PHYSICS', 1) => const Words('On').text,
      ('VISIBLE' || 'PHYSICS', 0) => const Words('Off').text,
      _ => _plain(keyframe, _value),
    };
  }

  static String _lengthOf(PropertyContext clip) =>
      switch (clip.value(_duration)) {
        final num ticks => huiPlural(
          'duration.tick_count',
          ticks.round(),
          oneEnglish: '{count} tick',
          otherEnglish: '{count} ticks',
        ),
        final Object? other => '${other ?? 0}',
      };

  static String _plain(PropertyContext part, JsonPath path) =>
      switch (part.value(path)) {
        final num number => const NumberRule().write(number.toDouble()),
        final Object? other => '${other ?? 0}',
      };

  static String _targetOf(PropertyContext track) =>
      track.text(_target, 'OFFSET_X').trim().toUpperCase();

  static String _blendOf(PropertyContext track) =>
      track.text(_blend, 'ADD').trim().toUpperCase();

  static String _nameOf(List<Choice> choices, String value) {
    for (final Choice choice in choices) {
      if (choice.$1 == value) return choice.$2.text;
    }
    return value;
  }

  /// A blend that the new target cannot have changes with it.
  static String? _changeTarget(PropertyContext track, Object? target) {
    final List<Choice> blends = _blendsOf('$target');
    final String blend = _blendOf(track);
    return track.document.writeAll(<JsonPath, Object?>{
      track.root.join(_target): target,
      if (!blends.any((Choice choice) => choice.$1 == blend))
        track.root.join(_blend): blends.first.$1,
    }, step: 'change track target');
  }

  static num _number(Object? value) => switch (value) {
    final num number => number,
    _ => 0,
  };

  /// Nothing changes until somebody moves one of its two keyframes.
  static Object? _newTrack(PropertyContext clip, int _) => <String, Object?>{
    'target': 'OFFSET_X',
    'blend': 'ADD',
    'keyframes': <Object?>[
      _keyframe(0, 0),
      if (_number(clip.value(_duration)) > 0)
        _keyframe(_number(clip.value(_duration)), 0),
    ],
  };

  static Map<String, Object?> _keyframe(num tick, num value) =>
      <String, Object?>{'tick': tick, 'value': value, 'easing': 'LINEAR'};

  /// At the end of the clip, or in the widest gap: two keyframes at one tick
  /// are refused.
  static Object? _newKeyframe(PropertyContext track, int _) {
    final num duration = _number(
      track.document.read(track.root.parent!.parent!.join(_duration)),
    );
    final List<(num, num)> all = <(num, num)>[
      if (track.value(_keyframes) case final List<Object?> frames)
        for (final Object? frame in frames)
          if (frame is Map<String, Object?>)
            (_number(frame['tick']), _number(frame['value'])),
    ]..sort(((num, num) a, (num, num) b) => a.$1.compareTo(b.$1));
    if (all.isEmpty) return _keyframe(0, 0);
    if (all.last.$1 < duration) return _keyframe(duration, all.last.$2);
    if (all.first.$1 > 0) return _keyframe(0, all.first.$2);
    int widest = 0;
    num gapAt(int index) => all[index + 1].$1 - all[index].$1;
    for (int index = 1; index < all.length - 1; index++) {
      if (gapAt(index) > gapAt(widest)) widest = index;
    }
    if (all.length < 2) return _keyframe(all.last.$1 + 1, all.last.$2);
    final num middle = all[widest].$1 + gapAt(widest) / 2;
    return _keyframe(
      gapAt(widest) < 2 ? middle : middle.floor(),
      all[widest].$2,
    );
  }
}
