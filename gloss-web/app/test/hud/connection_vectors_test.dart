library;

import 'package:gloss_editor/logic/connections_selection.dart';
import 'package:gloss_editor/model/gloss_connections.dart';
import 'package:test/test.dart';

import '../vectors/cases.dart';

void main() {
  vectors('connection-lines', (VectorCase row) {
    final VectorCase document = objectOf(row['document']);
    // The editor wants the words of a section, the plugin takes none for ''.
    for (final String key in glossConnectionsSectionKeys) {
      if (document[key] case final VectorCase section) {
        section.putIfAbsent(
          'presentation',
          () => <String, Object?>{'text': ''},
        );
      }
    }
    final GlossConnectionLine line = glossConnectionLine(
      GlossConnectionsDoc.fromJson(document),
      row['event']! as String,
      subject: viewer(number(row['health'])),
      reader: viewer(number(row['health'])),
    );
    expect(line.announced, row['announced']);
    if (line.announced) expect(line.text, row['text']);
  });
}
