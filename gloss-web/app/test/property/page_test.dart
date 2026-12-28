/// What Properties shows, and what its fields do with a value.
library;

import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/page_rows.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/rows/number_rows.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  late ScreenDriver screen;
  late EditorStore store;

  Future<void> show(
    WorkspaceDocKind kind, {
    EditorMode mode = EditorMode.advanced,
  }) async {
    screen = await ScreenDriver.open(
      host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
      mode: mode,
    );
    store = screen.session.open!.store;
  }

  PageRows rows({String query = '', bool onlySet = false}) {
    final PartTree parts = screen.session.parts!;
    return PageRows.read(parts.whole, parts, query: query, onlySet: onlySet);
  }

  int shown(PageRows page) => page.groups.fold(
    0,
    (int sum, PageGroup group) => sum + group.rows.length,
  );

  group('the rows of a page', () {
    test('Simple says how many settings Advanced has more', () async {
      const PageSpec page = PageSpec(<GroupSpec>[
        GroupSpec(
          id: 'general',
          label: Words('General'),
          rows: <RowSpec>[
            NumberRow(JsonPath('viewDistance'), Words('View range')),
            NumberRow(JsonPath('yaw'), Words('Yaw'), advanced: true),
          ],
        ),
        GroupSpec(
          id: 'more',
          label: Words('More'),
          advanced: true,
          rows: <RowSpec>[NumberRow(JsonPath('pitch'), Words('Pitch'))],
        ),
      ]);
      PageRows read() {
        final PartTree parts = screen.session.parts!;
        return PageRows.read(
          OpenPart(
            ref: PartRef.document,
            context: parts.whole.context,
            page: page,
          ),
          parts,
        );
      }

      await show(WorkspaceDocKind.hologram, mode: EditorMode.simple);
      expect(read().all, 1);
      expect(read().inAdvanced, 2);
      screen.page.run(() => screen.session.setMode(EditorMode.advanced));
      await screen.settle();
      expect(read().inAdvanced, 0);
      expect(
        read().groups.take(2).map((PageGroup group) => group.spec.id),
        <String>['general', 'more'],
      );
    });

    test('Set leaves only what the file says', () async {
      await show(WorkspaceDocKind.hologram);
      final PageRows set = rows(onlySet: true);
      expect(shown(set), set.set);
      expect(set.set, lessThan(set.all));
    });

    test('a search finds a setting by its name and by its key', () async {
      await show(WorkspaceDocKind.hologram);
      for (final String query in <String>[
        'View range',
        'viewrange',
        ' VIEW ',
        'Shadow radius',
      ]) {
        expect(shown(rows(query: query)), greaterThan(0), reason: query);
      }
      expect(rows(query: 'no such setting').groups, isEmpty);
    });
  });

  group('a number', () {
    const JsonPath range = JsonPath('viewDistance');

    test('is written while it is typed, and Undo takes it back', () async {
      await show(WorkspaceDocKind.hologram);
      final Object? before = range.read(store.json);
      await screen.edit('View range', '20');
      expect(range.read(store.json), 20);
      await screen.press('Undo change View range');
      expect(range.read(store.json), before);
    });
  });

  group('a field', () {
    late _Held priority;

    PageDriver show(NumberRule rule) {
      priority = _Held();
      final PageDriver page = PageDriver(_Priority(rule, priority));
      addTearDown(page.dispose);
      return page;
    }

    test('keeps the last number that is allowed', () {
      final PageDriver page = show(
        const NumberRule(whole: true, min: -1000, max: 1000),
      );
      page.field('Priority').edit('5000');
      expect(priority.number, 7);
      expect(priority.refused, 'At most 1000');
      page.field('Priority').edit('-5000');
      expect(priority.refused, 'At least -1000');
      page.field('Priority').edit('2.5');
      expect(priority.refused, 'Enter a whole number');
      page.field('Priority').edit('-12');
      expect(priority.number, -12);
      expect(priority.refused, isNull);
    });

    test('may be empty only where that means something', () {
      final PageDriver page = show(const NumberRule());
      page.field('Priority').edit('');
      expect(priority.number, 7);
      expect(priority.refused, 'Enter a number');

      final PageDriver other = show(const NumberRule(optional: true));
      other.field('Priority').edit('');
      expect(priority.number, isNull);
      expect(priority.refused, isNull);
    });
  });

  group('the clipboard', () {
    test('gives its text', () async {
      await show(WorkspaceDocKind.menu);
      screen.page.window.clipboard = 'copied';
      String? text;
      screen.page.run(() async => text = await screen.session.paste());
      await screen.until(() => text != null);
      expect(text, 'copied');
    });

    test('that is refused says so', () async {
      await show(WorkspaceDocKind.menu);
      screen.page.window.clipboard = null;
      bool done = false;
      screen.page.run(() async {
        expect(await screen.session.paste(), isNull);
        done = true;
      });
      await screen.until(() => done);
      expect(screen.session.toasts.toasts, isNotEmpty);
    });
  });
}

/// What a field has written and refused.
class _Held {
  double? number = 7;
  String? refused;
}

class _Priority extends StatefulWidget {
  const _Priority(this.rule, this.held);

  final NumberRule rule;
  final _Held held;

  @override
  State<_Priority> createState() => _PriorityState();
}

class _PriorityState extends State<_Priority> {
  @override
  Widget build(BuildContext context) => NumberField(
    label: 'Priority',
    value: widget.held.number,
    rule: widget.rule,
    onRefused: (String? why) => widget.held.refused = why,
    onWrite: (double? value) {
      setState(() => widget.held.number = value);
      return null;
    },
  );
}
