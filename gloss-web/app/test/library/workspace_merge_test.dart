/// What a workspace file adds to a workspace that has documents of its own.
library;

import 'dart:convert';

import 'package:gloss_editor/dialogs/workspace_merge.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/repositories.dart';

Workspace _workspace() {
  StorageService.area = MemoryStorage();
  final Workspace workspace = Workspace(
    repository: const LocalStorageWorkspaceRepository(),
  );
  addTearDown(workspace.dispose);
  return workspace;
}

WorkspaceDoc _menu(
  Workspace workspace,
  String id, {
  String? folder,
  String? to,
}) => workspace.create(
  title: id,
  runtimeId: id,
  folderId: folder,
  kind: WorkspaceDocKind.menu,
  json: jsonEncode(<String, Object?>{
    'offset': <num>[0, 0, 0],
    'components': <Object?>[
      <String, Object?>{
        'id': 'go',
        'offset': <num>[0, 0, 0],
        'data': <String, Object?>{
          'type': 'button',
          'icon': <String, Object?>{'type': 'text', 'text': id},
          'actions': <Object?>[
            if (to != null)
              <String, Object?>{
                'type': 'navigate',
                'target': to,
                'mode': 'push',
              },
          ],
        },
      },
    ],
  }),
);

void main() {
  test('what is there already is not added again', () {
    final Workspace here = _workspace();
    _menu(here, 'shop');
    final WorkspaceAdditions same = WorkspaceAdditions.of(
      here,
      folders: here.folders,
      documents: here.docs,
    );
    expect(same.documents, isEmpty);
    expect(same.known, 1);
  });

  test('a taken id gets a number', () {
    final Workspace here = _workspace();
    _menu(here, 'shop');
    final Workspace there = _workspace();
    _menu(there, 'shop', to: 'bank');
    _menu(there, 'bank', to: 'shop');
    final WorkspaceAdditions added = WorkspaceAdditions.of(
      here,
      folders: there.folders,
      documents: there.docs,
    );
    expect(
      <String?>{for (final WorkspaceDoc doc in added.documents) doc.runtimeId},
      <String>{'shop-02', 'bank'},
    );
    final String bank = added.documents
        .firstWhere((WorkspaceDoc doc) => doc.runtimeId == 'bank')
        .json;
    expect(bank, contains('"shop-02"'), reason: 'Its link follows.');
    expect(
      <String>{for (final WorkspaceDoc doc in added.documents) doc.id}
          .intersection(<String>{
            for (final WorkspaceDoc doc in there.docs) doc.id,
          }),
      isEmpty,
      reason: 'The ids of the editor are new, so that both files can be added.',
    );
  });

  test('a folder of the same name is used again, others are made', () {
    final Workspace here = _workspace();
    final WorkspaceFolder towns = here.createFolder(title: 'Towns');
    final Workspace there = _workspace();
    final WorkspaceFolder theirs = there.createFolder(title: 'Towns');
    final WorkspaceFolder inner = there.createFolder(
      title: 'North',
      parentId: theirs.id,
    );
    _menu(there, 'a', folder: theirs.id);
    _menu(there, 'b', folder: inner.id);
    final WorkspaceAdditions added = WorkspaceAdditions.of(
      here,
      folders: there.folders,
      documents: there.docs,
    );
    expect(added.folders.single.title, 'North');
    expect(added.folders.single.parentId, towns.id);
    WorkspaceDoc of(String id) =>
        added.documents.firstWhere((WorkspaceDoc doc) => doc.runtimeId == id);
    expect(of('a').folderId, towns.id);
    expect(of('b').folderId, added.folders.single.id);
  });

  test('a kind that exists once is left out and named', () {
    final Workspace here = _workspace();
    final String text = fixtureText(WorkspaceDocKind.motd);
    here.create(title: 'motd', json: text, kind: WorkspaceDocKind.motd);
    final Workspace there = _workspace();
    there.create(title: 'Other', json: '{}', kind: WorkspaceDocKind.motd);
    final WorkspaceAdditions added = WorkspaceAdditions.of(
      here,
      folders: there.folders,
      documents: there.docs,
    );
    expect(added.documents, isEmpty);
    expect(added.taken.single.title, 'Other');
  });
}
