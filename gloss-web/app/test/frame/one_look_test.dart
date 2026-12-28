/// The editor has one look: the one of the workbench. Colours, corners and
/// heights of its own stand only where a picture of the game needs them.
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  final Map<String, String> sources = <String, String>{
    for (final FileSystemEntity file in Directory(
      'lib',
    ).listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
  };

  /// What draws the game, with the colours of the game.
  bool draws(String path) =>
      path.startsWith('lib/stage/') ||
      path.contains('/stage') ||
      path.endsWith('_stage.dart');

  Iterable<String> screens() => sources.entries
      .where(
        (MapEntry<String, String> file) =>
            !draws(file.key) && RegExp(r'\bBoxStyle\(').hasMatch(file.value),
      )
      .map((MapEntry<String, String> file) => file.key);

  test('the theme is the workbench in the purple of Gloss', () {
    final String theme = sources['lib/session/theme.dart']!;
    expect(theme, contains('workbenchTheme('));
    expect(theme, contains('WorkAccent.purple'));
  });

  test('a screen has no colour of its own', () {
    final RegExp own = RegExp(
      r'\bColor(?:\(|\.from)|\bBoxGradient|\bBoxShadow',
    );
    expect(<String>[
      for (final String path in screens())
        if (own.hasMatch(sources[path]!)) path,
    ], isEmpty);
  });

  test('corners are the ones of the workbench', () {
    final RegExp corners = RegExp(r'BoxCorners\.all\(Length\.px\((\d+)\)\)');
    for (final String path in screens()) {
      for (final RegExpMatch match in corners.allMatches(sources[path]!)) {
        expect(int.parse(match[1]!), lessThanOrEqualTo(6), reason: path);
      }
    }
  });

  test('no letters are wider apart, and none are all capitals', () {
    final RegExp dressed = RegExp(
      r'letterSpacing:|textTransform|TextTransform|\.toUpperCase\(\)\)',
    );
    expect(<String>[
      for (final String path in screens())
        if (dressed.hasMatch(sources[path]!)) path,
    ], isEmpty);
  });
}
