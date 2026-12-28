import 'package:mcp_link/mcp_link.dart';

import '../property/specs.dart';
import '../stage/sample.dart';

const ObjectArg sampleArg = ObjectArg(
  <String, Arg>{
    'name': TextArg(longest: 40),
    'groups': ListArg(TextArg(), most: 64),
    'permissions': ListArg(TextArg(), most: 256),
    'world': TextArg(longest: 100),
    'health': NumberArg(least: 0, most: 2048),
    'maxHealth': NumberArg(least: 1, most: 2048),
    'level': WholeArg(least: 0, most: 21863),
    'ping': WholeArg(least: 0, most: 99999),
    'gameMode': TextArg(
      choices: <String>['survival', 'creative', 'adventure', 'spectator'],
    ),
    'distance': NumberArg(
      about: 'Blocks to what the document shows.',
      least: 1,
      most: 160,
    ),
    'sneaks': FlagArg(),
    'online': WholeArg(least: 0, most: 1000000),
    'maxOnline': WholeArg(least: 0, most: 1000000),
    'more': AnyArg(
      about: 'An object with what only this kind of document asks. A name that it does not know answers with those it knows.',
    ),
  },
  about: 'The player who looks. Without it he is Builder, in the world "world" and in the group "default".',
);

/// Writes the values of [sampleArg] into [sample]. [rows] are those of the
/// kind of the document.
void fillSample(Sample sample, Json values, KindSpec spec) {
  Set<String>? names(String key) => switch (values[key]) {
    final List<Object?> list => list.cast<String>().toSet(),
    _ => null,
  };
  double? number(String key) => (values[key] as num?)?.toDouble();
  int? whole(String key) => (values[key] as num?)?.toInt();
  sample
    ..name = values['name'] as String? ?? sample.name
    ..groups = names('groups') ?? sample.groups
    ..permissions = names('permissions') ?? sample.permissions
    ..world = values['world'] as String? ?? sample.world
    ..maxHealth = number('maxHealth') ?? sample.maxHealth
    ..health = number('health') ?? sample.health
    ..level = whole('level') ?? sample.level
    ..ping = whole('ping') ?? sample.ping
    ..gameMode = switch (values['gameMode']) {
      final String name => SampleGameMode.values.byName(name),
      _ => sample.gameMode,
    }
    ..distance = number('distance') ?? sample.distance
    ..sneaks = values['sneaks'] as bool? ?? sample.sneaks
    ..online = whole('online') ?? sample.online
    ..maxOnline = whole('maxOnline') ?? sample.maxOnline;
  switch (values['more']) {
    case null:
      return;
    case final Json more:
      for (final MapEntry<String, Object?> each in more.entries) {
        final SampleRow row = _rowOf(spec, each.key);
        sample.setExtra(spec.kind, row, _valueFor(row, each.value));
      }
    case _:
      throw const Refusal('sample/more is an object.');
  }
}

SampleRow _rowOf(KindSpec spec, String name) {
  final Map<String, SampleRow> rows = <String, SampleRow>{
    for (final SampleRow row in spec.sampleRows)
      if (row is! SampleFact) row.id: row,
  };
  return rows[name] ??
      (throw Refusal(
        rows.isEmpty
            ? 'This kind of document asks nothing more about the player.'
            : 'No value $name here. This kind has ${rows.values.map(_words).join(', ')}.',
      ));
}

String _words(SampleRow row) => switch (row) {
  SampleText() => '${row.id} (text)',
  SampleNumber(:final double min, :final double max) =>
    '${row.id} (${_plain(min)} to ${_plain(max)})',
  SampleSwitch() => '${row.id} (true or false)',
  SampleChoice(:final List<(String, Words)> options) =>
    '${row.id} (${options.map(((String, Words) each) => each.$1).join(', ')})',
  SampleFact() => row.id,
};

String _plain(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

Object _valueFor(SampleRow row, Object? value) {
  final Object? taken = switch ((row, value)) {
    (SampleText(:final String? Function(String text)? check), final String text)
        when check?.call(text) == null =>
      text,
    (SampleNumber(:final double min, :final double max), final num number)
        when number >= min && number <= max =>
      number.toDouble(),
    (SampleSwitch(), final bool on) => on,
    (SampleChoice(:final List<(String, Words)> options), final String name)
        when options.any(((String, Words) each) => each.$1 == name) =>
      name,
    _ => null,
  };
  return taken ??
      (throw Refusal(
        'sample/more/${row.id} cannot be that. It is ${_words(row)}.',
      ));
}
