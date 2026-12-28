/// When the runtime id stands beside the title, and when it would repeat it.
library;

import 'package:gloss_editor/frame/document_words.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

WorkspaceDoc _named(String title, String? runtimeId) => WorkspaceDoc(
  id: 'a',
  title: title,
  runtimeId: runtimeId,
  json: '{}',
  updatedAt: 0,
  folderId: null,
);

void main() {
  test('an id that the title already says is left out', () {
    expect(idBeside(_named('Hits', 'hits')), isNull);
    expect(idBeside(_named('Market Place', 'market_place')), isNull);
    expect(idBeside(_named('Café', 'cafe')), 'cafe');
    expect(idBeside(_named('Market', 'bank')), 'bank');
    expect(idBeside(_named('Market', null)), isNull);
  });
}
