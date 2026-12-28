/// The results of the plugin's own classes, written by `PreviewVectorsTest`
/// into `src/test/resources/preview_vectors`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:test/test.dart';

import '../support/gloss_repository.dart';

typedef VectorCase = Map<String, Object?>;

const double within = 1e-4;

final Directory vectorsDirectory = Directory(
  glossRepositoryFilePath('src/test/resources/preview_vectors'),
);

List<VectorCase> readCases(String topic) {
  final Object? raw = jsonDecode(
    readGlossText(File('${vectorsDirectory.path}/$topic.json')),
  );
  return (raw! as List<Object?>).cast<VectorCase>();
}

/// One test for a topic; a failing case names itself and does not hide others.
void vectors(String topic, void Function(VectorCase row) check) {
  test(topic, () {
    final List<VectorCase> rows = readCases(topic);
    expect(rows, isNotEmpty);
    final List<String> failures = <String>[];
    for (int index = 0; index < rows.length; index++) {
      try {
        check(rows[index]);
      } on TestFailure catch (failure) {
        final String row = jsonEncode(rows[index]);
        failures.add(
          'case $index ${row.length > 900 ? '${row.substring(0, 900)}…' : row}'
          '\n${failure.message}',
        );
      }
    }
    if (failures.isNotEmpty) {
      fail(
        '${failures.length} of ${rows.length} cases differ\n'
        '${failures.take(4).join('\n')}',
      );
    }
  });
}

double number(Object? value) => switch (value) {
  'NaN' => double.nan,
  'Infinity' => double.infinity,
  '-Infinity' => double.negativeInfinity,
  final num number => number.toDouble(),
  _ => throw FormatException('Not a number: $value'),
};

int whole(Object? value) => (value! as num).toInt();

List<double> numbers(Object? value) => <double>[
  for (final Object? entry in value! as List<Object?>) number(entry),
];

List<String> texts(Object? value) => (value! as List<Object?>).cast<String>();

List<VectorCase> rowsOf(Object? value) =>
    (value! as List<Object?>).cast<VectorCase>();

VectorCase objectOf(Object? value) => value! as VectorCase;

Matcher near(Object? value, [double delta = within]) {
  final double wanted = number(value);
  return wanted.isNaN || wanted.isInfinite
      ? equals(wanted)
      : closeTo(wanted, delta * (wanted.abs() > 1 ? wanted.abs() : 1));
}

Matcher nearAll(Object? values, [double delta = within]) => pairwiseCompare(
  numbers(values),
  (double wanted, double given) =>
      near(wanted, delta).matches(given, <Object?, Object?>{}),
  'within $delta of',
);

/// The viewer of the cases with conditions: `viewer.health` and permissions.
GlossConditionContext viewer(
  double health, {
  Set<String> permissions = const <String>{},
}) => scopeOf(<String, Object?>{
  'viewer.health': health,
}, permissions: permissions);

GlossConditionContext scopeOf(
  Object? values, {
  Set<String> permissions = const <String>{},
}) => GlossConditionContext(
  variables: <String, Object?>{
    for (final MapEntry<String, Object?> value in objectOf(values).entries)
      value.key: switch (value.value) {
        final num number => number.toDouble(),
        final Object? other => other,
      },
  },
  permissions: permissions,
);
