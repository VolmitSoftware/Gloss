/// One workspace open in two tabs: one edits, the other waits, and either can
/// take over without losing what the other one saved.
library;

import 'dart:async';

import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import '../support/shared_store.dart';

void main() {
  Set<String> ids(ScreenDriver screen) => <String>{
    for (final matter in screen.session.attention.matters) matter.id,
  };

  late SharedStore store;
  late SharedLocks locks;

  Future<ScreenDriver> tab({String address = '#/workspace'}) async {
    final MemoryHost host = MemoryHost(
      workspaces: store.openWorkspaces,
      tabs: locks.tab(),
    );
    return ScreenDriver.open(host: host, address: address);
  }

  Future<void> say(ScreenDriver screen, String range) async {
    await screen.edit('View range', range);
    await screen.key('s', mod: true);
    await screen.until(() => screen.shows('Saved'));
  }

  Future<String> stored() async {
    final Workspace read = await Workspace.open(
      repository: store.openWorkspaces(),
    );
    addTearDown(read.dispose);
    return read.docs
        .firstWhere((WorkspaceDoc one) => one.title == 'hologram')
        .json;
  }

  setUp(() async {
    store = SharedStore();
    locks = SharedLocks();
    await fixtureHost(
      host: MemoryHost(workspaces: store.openWorkspaces),
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.hologram,
        WorkspaceDocKind.scoreboard,
      ],
    );
  });

  test('should edit on after taking over and after being taken over', () async {
    final ScreenDriver first = await tab();
    final ScreenDriver second = await tab();
    expect(ids(second), <String>{'other-tab'});

    await say(first, '20');
    await second.press('Edit here');
    await second.until(() => ids(second).isEmpty);
    await first.settle();
    expect(ids(first), <String>{'other-tab'});
    await say(second, '24');
    expect(ids(second), isEmpty);
    expect(await stored(), contains('24'));

    await first.press('Edit here');
    await first.until(() => ids(first).isEmpty);
    await say(first, '28');
    expect(ids(first), isEmpty);
    expect(await stored(), contains('28'));
  });

  test('should not write the document that a waiting tab opened', () async {
    final ScreenDriver first = await tab();
    final Workspace workspace = first.session.open!.workspace;
    final int before = store.writes;
    final ScreenDriver second = await tab(
      address:
          '#/workspace/${workspace.id}/document/'
          '${fixtureId(workspace, WorkspaceDocKind.scoreboard)}',
    );
    expect(second.session.open!.workspace.active!.title, 'scoreboard');
    expect(ids(second), <String>{'other-tab'});
    await first.settle();
    expect(ids(first), isEmpty);
    expect(store.writes, before);
    await say(first, '20');
    expect(ids(first), isEmpty);
  });

  test('should keep the workspace when it is read again', () async {
    final ScreenDriver first = await tab();
    final ScreenDriver second = await tab();
    unawaited(first.session.reload());
    await first.until(() => first.session.place == Place.editor);
    expect(ids(first), isEmpty);
    expect(ids(second), <String>{'other-tab'});
  });

  test('should say saved once a write has landed, without another event', () async {
    final ScreenDriver screen = await tab();
    await screen.press('Library');
    await screen.press('scoreboard');
    expect(screen.shows('Saving'), isFalse);
    await screen.press('hologram');
    expect(screen.shows('Saving'), isFalse);
    await screen.edit('View range', '20');
    expect(screen.shows('Saving'), isTrue);
    await screen.wait(const Duration(seconds: 3));
    expect(screen.shows('Saving'), isFalse);
    expect(screen.shows('Saved'), isTrue);
  });

  test('should not say saving when only another tab is shown', () async {
    final ScreenDriver screen = await tab();
    await screen.press('Library');
    await screen.press('hologram');
    await screen.wait(const Duration(seconds: 3));
    final String before = screen.session.attention.saved.text;
    await screen.press('Properties');
    expect(screen.session.attention.saved.text, before);
    await screen.wait(const Duration(seconds: 3));
    expect(screen.session.attention.saved.text, before);
  });

  test('should write what was opened before the lock was there', () async {
    final ScreenDriver screen = await tab();
    final Workspace workspace = screen.session.open!.workspace;
    screen.session.documents.open(
      fixtureId(workspace, WorkspaceDocKind.scoreboard),
    );
    await screen.settle();
    final Workspace read = await Workspace.open(
      repository: store.openWorkspaces(),
    );
    addTearDown(read.dispose);
    expect(read.active!.title, 'scoreboard');
    expect(screen.session.place, Place.editor);
  });
}
