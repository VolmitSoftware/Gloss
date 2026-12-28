/// The findings of the whole workspace: how they are gathered and how the
/// panel under the document leads to them.
library;

import 'dart:convert';

import 'package:gloss_editor/attention/problem_count.dart';
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/problems/problem_index.dart';
import 'package:gloss_editor/problems/problems_panel.dart';
import 'package:gloss_editor/session/open_workspace.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// A menu with a picture that no server can read, and with two components of
/// one id.
final String _broken = _breakMenu();
String _breakMenu() {
  final Map<String, Object?> menu =
      jsonDecode(fixtureText(WorkspaceDocKind.menu)) as Map<String, Object?>;
  Map<String, Object?> picture(String path) => <String, Object?>{
    'id': 'twice',
    'offset': <double>[0, 0, 0],
    'data': <String, Object?>{
      'type': 'decoration',
      'icon': <String, Object?>{'type': 'textImage', 'path': path},
    },
  };
  menu['components'] = <Object?>[picture('/a.png'), picture('a.png')];
  return jsonEncode(menu);
}

Future<MemoryHost> _host({int broken = 1, int sound = 1}) async {
  final MemoryHost host = MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  for (int number = 0; number < broken; number++) {
    workspace.create(
      title: 'Broken $number',
      runtimeId: 'broken-$number',
      json: _broken,
      kind: WorkspaceDocKind.menu,
    );
  }
  for (int number = 0; number < sound; number++) {
    workspace.create(
      title: 'Sound $number',
      runtimeId: 'sound-$number',
      json: fixtureText(WorkspaceDocKind.scoreboard),
      kind: WorkspaceDocKind.scoreboard,
    );
  }
  await workspace.writesSettled;
  workspace.dispose();
  return host;
}

void main() {
  ProblemIndex index(ScreenDriver screen) => screen.session.open!.problems;
  WorkspaceDoc named(ScreenDriver screen, String title) => screen
      .session
      .open!
      .workspace
      .docs
      .firstWhere((WorkspaceDoc doc) => doc.title == title);

  Future<ScreenDriver> open({int broken = 1, double width = 1440}) async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await _host(broken: broken),
      width: width,
    );
    final OpenWorkspace workspace = screen.session.open!;
    screen.page.run(
      () => screen.session.documents.open(named(screen, 'Sound 0').id),
    );
    await screen.until(() => !workspace.problems.checking);
    return screen;
  }

  test('a document that is not open is checked as well', () async {
    final ScreenDriver screen = await open();
    final String broken = named(screen, 'Broken 0').id;
    expect(screen.session.open!.workspace.activeId, isNot(broken));
    expect(index(screen).countOf(broken).errors, greaterThan(0));
    expect(
      index(screen).problemsOf(broken).map((Problem one) => one.issue.path),
      contains(startsWith('components[1]')),
    );
  });

  test(
    'text in Code that cannot be applied counts, until it is gone',
    () async {
      final ScreenDriver screen = await open(broken: 0);
      final OpenWorkspace workspace = screen.session.open!;
      final String id = workspace.workspace.activeId!;
      final int before = index(screen).countOf(id).errors;
      await screen.press('Code');
      for (final (String typed, Matcher says) in <(String, Matcher)>[
        ('{\n  "lines": [,', equals('Not valid JSON at line 2')),
        // JSON, but no scoreboard.
        ('[]', contains('not a scoreboard')),
        ('', contains('Not valid JSON')),
      ]) {
        screen.page.role('textbox', 'Code').edit(typed);
        await screen.until(
          () => says.matches(
            index(screen).refusedIn(id)?.message,
            <Object?, Object?>{},
          ),
        );
        await screen.settle();
        expect(index(screen).countOf(id).errors, before + 1, reason: typed);
        expect(screen.shows('No problems'), isFalse, reason: typed);
        if (typed.isNotEmpty) {
          expect(screen.shows(index(screen).refusedIn(id)!.message), isTrue);
        }
      }
      screen.page.run(() => workspace.drafts.drop(id));
      await screen.settle();
      expect(index(screen).countOf(id).errors, before);
    },
  );

  test('notes are counted in words, but mark no row', () {
    final ProblemCount count = ProblemCount.of(const <HuiIssue>[
      HuiIssue(severity: HuiSeverity.info, path: '', message: 'a'),
      HuiIssue(severity: HuiSeverity.info, path: '', message: 'b'),
    ]);
    expect(count.text, '2 notes');
    expect(count.isEmpty, isTrue);
    expect((count + ProblemCount.none).text, '2 notes');
    expect(ProblemCount.none.text, 'No problems');
  });

  test('it is checked again when it changes', () async {
    final ScreenDriver screen = await open();
    final WorkspaceDoc broken = named(screen, 'Broken 0');
    screen.page.run(
      () => screen.session.open!.workspace.updateDocuments(
        <WorkspaceDocumentUpdate>[
          WorkspaceDocumentUpdate(
            documentId: broken.id,
            json: fixtureText(WorkspaceDocKind.menu),
          ),
        ],
      ),
    );
    await screen.until(() => index(screen).countOf(broken.id).errors == 0);
  });

  test('many documents are checked in several steps', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await _host(broken: 60),
    );
    final ProblemIndex problems = index(screen);
    int told = 0;
    problems.addListener(() => told++);
    await screen.until(() => problems.checking);
    screen.expectText(problems.total.isEmpty ? 'Checking' : ', checking');
    await screen.until(() => !problems.checking);
    await screen.settle();
    expect(screen.session.attention.checking, isFalse);
    expect(screen.shows('hecking'), isFalse);
    expect(told, greaterThan(0));
    for (int number = 0; number < 60; number++) {
      expect(
        problems.countOf(named(screen, 'Broken $number').id).errors,
        greaterThan(0),
        reason: 'Broken $number',
      );
    }
  });

  test('errors come first, whatever document they are in', () async {
    final ScreenDriver screen = await open(broken: 3);
    final List<int> order = <int>[
      for (final Problem problem in index(screen).all) problem.severity.index,
    ];
    expect(order, List<int>.of(order)..sort());
    expect(order.first, HuiSeverity.error.index);
  });

  for (final double width in const <double>[1440, 390]) {
    test('at $width a press leads to the part', () async {
      final ScreenDriver screen = await open(width: width);
      screen.page.run(() => screen.session.ui.problemsOpen = true);
      await screen.settle();
      await screen.press('Workspace ${index(screen).all.length}');
      final Problem first = index(screen).all.first;
      await screen.press('Error, Broken 0, ${first.issue.message}');
      expect(screen.session.open!.workspace.active!.title, 'Broken 0');
      expect(screen.session.ui.part.group, 'components');
      // On a phone the list would hide where it leads.
      expect(screen.session.ui.problemsOpen, width > 760);
    });
  }

  test('in Code a press goes to the place in the text', () async {
    final ScreenDriver screen = await open();
    screen.page.run(() {
      screen.session.documents.open(named(screen, 'Broken 0').id);
      screen.session.open!.store.view = EditorView.code;
      screen.session.ui.problemsOpen = true;
    });
    await screen.settle();
    final Problem first = index(screen)
        .problemsOf(named(screen, 'Broken 0').id)
        .first;
    await screen.press('Error, ${first.issue.message}');
    expect(screen.session.open!.store.view, EditorView.code);
    expect(screen.session.ui.reveal!.path.text, isNotEmpty);
  });

  test('a press opens the look and then the component inside', () async {
    final ScreenDriver screen = await open();
    final Map<String, Object?> menu =
        jsonDecode(_broken) as Map<String, Object?>;
    menu['variants'] = <Object?>[
      <String, Object?>{
        'id': 'night',
        'when': 'false',
        'components': menu['components'],
      },
    ];
    menu['components'] = <Object?>[];
    final Workspace workspace = screen.session.open!.workspace;
    screen.page.run(
      () => screen.session.open!.store.newMenuDocumentFromJson(
        name: 'Nested',
        runtimeId: 'nested',
        json: jsonEncode(menu),
      ),
    );
    await screen.until(
      () => index(screen).problemsOf(workspace.activeId!).isNotEmpty,
    );
    final Problem inside = index(screen)
        .problemsOf(workspace.activeId!)
        .firstWhere(
          (Problem one) =>
              one.issue.path.startsWith('variants[0].components[1]'),
        );
    screen.page.run(
      () => showProblem(screen.session, workspace.activeId!, inside.issue),
    );
    expect(screen.session.ui.part.group, 'components');
    expect(screen.session.open!.store.openLookId, 'night');
  });

  test('without a problem the panel says so', () async {
    final ScreenDriver screen = await ScreenDriver.open();
    screen.page.run(() => screen.session.ui.problemsOpen = true);
    await screen.settle();
    screen.expectText('No problems');
  });
}
