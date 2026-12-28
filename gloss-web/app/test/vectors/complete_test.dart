/// Every result of the plugin that `PreviewVectorsTest` writes is read here.
library;

import 'dart:io';

import 'package:test/test.dart';

import 'cases.dart';

void main() {
  test('each result file has a test', () {
    final String tests = <String>[
      for (final String folder in const <String>['test/vectors', 'test/hud'])
        for (final FileSystemEntity file in Directory(folder).listSync())
          if (file is File && file.path.endsWith('_test.dart'))
            file.readAsStringSync(),
    ].join();
    final List<String> topics = <String>[
      for (final FileSystemEntity file in vectorsDirectory.listSync())
        if (file.path.endsWith('.json'))
          file.uri.pathSegments.last.replaceFirst('.json', ''),
    ]..sort();
    expect(topics, isNotEmpty);
    expect(
      topics.where((String topic) => !tests.contains("'$topic'")),
      isEmpty,
    );
  });
}
