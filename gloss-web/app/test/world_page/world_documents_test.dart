import 'package:gloss_editor/model/gloss_hologram.dart';
import 'package:gloss_editor/model/gloss_scoreboard.dart';
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_documents.dart';
import 'package:test/test.dart';

import 'world_fixture.dart';

const String _board =
    '{"schemaVersion":2,"show":true,"select":{"priority":1,"when":true},'
    '"presentation":{"title":"One","lines":[{"text":"a"}]},"variants":[]}';

void main() {
  late EditorStore store;
  late WorldDocuments documents;
  void open(List<ExampleDocument> set) {
    store = storeOf(set);
    documents = WorldDocuments(store);
  }

  tearDown(() => store.dispose());

  test('they stand by the names of their files, and by kind', () {
    open(ExampleSet.documents);
    expect(documents.of<GlossHologramDoc>().keys, <String>[
      'particles',
      'showcase',
    ]);
    expect(
      documents.named<GlossScoreboardDoc>('showcase')!.type.noun,
      'scoreboard',
    );
    expect(documents.named<GlossScoreboardDoc>('particles'), isNull);
  });

  test('equal names keep one order, whatever was opened first', () {
    List<String> order(Iterable<ExampleDocument> set) {
      open(set.toList());
      final List<String> kinds = <String>[
        for (final DocumentReading it in documents.all)
          if (it.runtimeId == 'default') it.type.kind.name,
      ];
      return kinds;
    }

    final List<String> kinds = order(ExampleSet.documents);
    expect(kinds.length, greaterThan(2));
    expect(order(ExampleSet.documents.reversed), kinds);
  });

  test('nothing is read twice', () {
    open(ExampleSet.documents);
    final List<DocumentReading> before = documents.all;
    final int revision = documents.revision;
    expect(documents.refresh(), isFalse);
    expect(documents.revision, revision);
    expect(identical(documents.all, before), isTrue);
  });

  test('an edit of the open document counts before it is saved', () {
    open(const <ExampleDocument>[('scoreboard', 'one', _board)]);
    expect(store.openDocument(documents.all.single.id), isTrue);
    documents.refresh();
    expect(store.applyCode(_board.replaceAll('One', 'Two')), isTrue);
    expect(documents.refresh(), isTrue);
    expect(
      documents.of<GlossScoreboardDoc>()['one']!.presentation.title,
      'Two',
    );
    expect(documents.all.single.json['show'], isTrue);
  });

  test('a file that cannot be read stays in the list, without a model', () {
    open(const <ExampleDocument>[
      ('scoreboard', 'one', _board),
      ('scoreboard', 'broken', '{"schemaVersion":2,"presentation":7}'),
    ]);
    expect(documents.all, hasLength(2));
    expect(documents.of<GlossScoreboardDoc>().keys, <String>['one']);
    expect(
      documents.all.firstWhere((it) => it.runtimeId == 'broken').unread,
      isNotNull,
    );
  });
}
