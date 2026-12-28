import '../l10n/hui_localizations.dart';
import '../logic/gloss_show.dart';
import '../logic/number_value.dart';
import '../logic/preview_expr.dart';
import '../logic/world/viewer_change.dart';
import '../model/preview_doc.dart' show previewShowExpression;
import '../stage/sample.dart';

/// A change of the sample that makes a condition hold.
final class SampleChange {
  const SampleChange(this.words, this.apply);

  /// Which value becomes what, in a few words.
  final String words;
  final void Function(Sample sample) apply;

  /// What has to change so that every one of [conditions] holds for [sample].
  /// Null when they hold already, and when no value of the sample decides it.
  static SampleChange? towards(
    Iterable<Object?> conditions,
    Sample sample, {
    String permission = '',
  }) {
    final List<ViewerChange> changes = <ViewerChange>[
      if (permission.isNotEmpty && !sample.hasPermission(permission))
        ViewerPermission(permission, has: true),
    ];
    for (final Object? condition in conditions) {
      if (glossShowMatches(condition, scope: sample.condition())) continue;
      if (condition is! String) return null;
      try {
        if (previewShowExpression(condition) case final String source) {
          final List<ViewerChange>? found = changesFor(
            parsePreviewExpr(source),
          );
          if (found == null) return null;
          changes.addAll(found);
        }
      } on PExprException {
        return null;
      }
    }
    final List<(String, void Function(Sample))> steps =
        <(String, void Function(Sample))>[];
    for (final ViewerChange change in changes) {
      final (String, void Function(Sample))? step = _step(change, sample);
      if (step == null) return null;
      if (step.$1.isEmpty || steps.any((it) => it.$1 == step.$1)) continue;
      steps.add(step);
    }
    if (steps.isEmpty) return null;
    void apply(Sample on) {
      for (final (String, void Function(Sample)) step in steps) {
        step.$2(on);
      }
    }

    final Sample tried = _copyOf(sample);
    apply(tried);
    final bool holds =
        (permission.isEmpty || tried.hasPermission(permission)) &&
        conditions.every(
          (Object? it) => glossShowMatches(it, scope: tried.condition()),
        );
    return holds
        ? SampleChange(steps.map((it) => it.$1).join(', '), apply)
        : null;
  }

  static (String, void Function(Sample))? _step(
    ViewerChange change,
    Sample now,
  ) => switch (change) {
    ViewerPermission(:final String name, has: true) => (
      huiText('Permission {name}', <String, Object?>{'name': name}),
      (Sample it) => it.permissions = <String>{...it.permissions, name},
    ),
    ViewerPermission(:final String name) => (
      huiText('Without {name}', <String, Object?>{'name': name}),
      (Sample it) => it.permissions = it.permissions.difference(<String>{name}),
    ),
    ViewerGroup(:final String name, has: true) => (
      huiText('Group {name}', <String, Object?>{'name': name}),
      (Sample it) => it.groups = <String>{...it.groups, name},
    ),
    ViewerGroup(:final String name) => (
      huiText('Without {name}', <String, Object?>{'name': name}),
      (Sample it) => it.groups = it.groups.difference(<String>{name}),
    ),
    ViewerValue(:final String name, :final Object value) => _value(
      name,
      value,
      now,
    ),
  };

  static (String, void Function(Sample))? _value(
    String name,
    Object value,
    Sample now,
  ) {
    final List<String> path = name.split('.');
    if (path.length != 2) return null;
    final bool isPerson = const <String>{
      'viewer',
      'player',
      'subject',
      'source',
    }.contains(path.first);
    (String, void Function(Sample)) number(
      String label,
      double to,
      void Function(Sample) apply,
    ) => ('$label ${formatNumber(to)}', apply);

    return switch ((isPerson ? 'person' : path.first, path.last, value)) {
      ('person', 'name', final String to) => (
        '${huiText('Name')} $to',
        (Sample it) => it.name = to,
      ),
      ('person', 'world', final String to) ||
      (
        'world',
        'name',
        final String to,
      ) => ('${huiText('World')} $to', (Sample it) => it.world = to),
      ('person', 'gameMode', final String to)
          when SampleGameMode.values.any((mode) => mode.name == to) =>
        (
          SampleGameMode.values.byName(to).label.text,
          (Sample it) => it.gameMode = SampleGameMode.values.byName(to),
        ),
      ('person', 'health', final double to) => number(
        huiText('Health'),
        to,
        (Sample it) => it.health = to,
      ),
      ('person', 'maxHealth', final double to) => number(
        huiText('Max health'),
        to,
        (Sample it) => it.maxHealth = to,
      ),
      ('person', 'healthPercent', final double to) => number(
        huiText('Health'),
        now.maxHealth * to / 100,
        (Sample it) => it.health = it.maxHealth * to / 100,
      ),
      ('person', 'level', final double to) => number(
        huiText('Level'),
        to,
        (Sample it) => it.level = to.round(),
      ),
      ('person', 'ping', final double to) => number(
        huiText('Ping'),
        to,
        (Sample it) => it.ping = to.round(),
      ),
      ('world', 'time', final double to) => number(
        huiText('Time of day'),
        to % 24000,
        (Sample it) => it.time = to.round(),
      ),
      ('server', 'online', final double to) => number(
        huiText('Online'),
        to,
        (Sample it) => it.online = to.round(),
      ),
      ('server', 'maxPlayers', final double to) => number(
        huiText('Maximum players'),
        to,
        (Sample it) => it.maxOnline = to.round(),
      ),
      _ => null,
    };
  }

  static Sample _copyOf(Sample from) => Sample()
    ..name = from.name
    ..groups = from.groups
    ..permissions = from.permissions
    ..world = from.world
    ..maxHealth = from.maxHealth
    ..health = from.health
    ..level = from.level
    ..ping = from.ping
    ..gameMode = from.gameMode
    ..time = from.time
    ..online = from.online
    ..maxOnline = from.maxOnline;
}
