import 'package:gloss_editor/library/library_list.dart';
import 'package:gloss_editor/config/kind_groups.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

WorkspaceDoc _doc(
  String title, {
  String? runtimeId,
  WorkspaceDocKind kind = WorkspaceDocKind.menu,
  String id = '',
  String? folderId,
}) => WorkspaceDoc(
  id: id.isEmpty ? title : id,
  title: title,
  runtimeId: runtimeId,
  json: '{}',
  updatedAt: 0,
  folderId: folderId,
  kind: kind,
);

WorkspaceFolder _folder(String id, {String? parentId}) =>
    WorkspaceFolder(id: id, title: id, updatedAt: 0, parentId: parentId);

/// Each line as `<depth><what it is>:<name>` for compact expectations.
List<String> _shape(List<LibraryLine> lines) => <String>[
  for (final LibraryLine line in lines)
    '${line.depth}${line.type.name[0]}:'
        '${line.folder?.title ?? line.group?.name ?? line.kind?.name ?? line.doc!.title}',
];

void main() {
  group('libraryDocumentMatches', () {
    final WorkspaceDoc lobby = _doc(
      'Lobby selector',
      runtimeId: 'hub-main',
      kind: WorkspaceDocKind.scoreboard,
    );

    test('an empty or blank query matches every document', () {
      expect(libraryDocumentMatches(lobby, ''), isTrue);
      expect(libraryDocumentMatches(lobby, '   '), isTrue);
    });

    test('matches the title ignoring case and outer spaces', () {
      expect(libraryDocumentMatches(lobby, 'LOBBY'), isTrue);
      expect(libraryDocumentMatches(lobby, '  selector '), isTrue);
    });

    test('matches the runtime id', () {
      expect(libraryDocumentMatches(lobby, 'hub-m'), isTrue);
    });

    test('matches the kind label, plural or singular', () {
      expect(libraryDocumentMatches(lobby, 'scoreboards'), isTrue);
      expect(libraryDocumentMatches(lobby, 'Scoreboard'), isTrue);
    });

    test('matches the folder that the caller names', () {
      expect(libraryDocumentMatches(lobby, 'arcade'), isFalse);
      expect(
        libraryDocumentMatches(lobby, 'arcade', folder: 'Shops / Arcade'),
        isTrue,
      );
    });

    test('does not match unrelated text', () {
      expect(libraryDocumentMatches(lobby, 'hologram'), isFalse);
      expect(
        libraryDocumentMatches(_doc('Map', kind: WorkspaceDocKind.panel), 'x'),
        isFalse,
      );
    });
  });

  test('documents sort by kind group, then kind, then title', () {
    final List<WorkspaceDoc> docs = <WorkspaceDoc>[
      _doc('beta', kind: WorkspaceDocKind.hologram),
      _doc('Zeta', kind: WorkspaceDocKind.menu),
      _doc('alpha', kind: WorkspaceDocKind.hologram),
      _doc('Gamma', kind: WorkspaceDocKind.animation),
      _doc('Board', kind: WorkspaceDocKind.scoreboard),
      _doc('Card', kind: WorkspaceDocKind.containerPreview),
      _doc('apple', kind: WorkspaceDocKind.menu),
    ]..sort(compareLibraryDocuments);
    expect(
      <String>[for (final WorkspaceDoc doc in docs) doc.title],
      <String>['apple', 'Zeta', 'Card', 'Board', 'alpha', 'beta', 'Gamma'],
    );
  });

  test('documents group under their kind group headings in group order', () {
    final List<LibraryGroup> groups = groupLibraryDocuments(<WorkspaceDoc>[
      _doc('Names', kind: WorkspaceDocKind.names),
      _doc('Tag', kind: WorkspaceDocKind.nametag),
      _doc('Zed', kind: WorkspaceDocKind.menu),
      _doc('Anchor', kind: WorkspaceDocKind.inventory),
    ]);
    expect(
      <KindGroup>[for (final LibraryGroup group in groups) group.group],
      <KindGroup>[KindGroup.screens, KindGroup.players, KindGroup.shared],
    );
    expect(
      <String>[
        for (final WorkspaceDoc doc in groups.first.documents) doc.title,
      ],
      <String>['Zed', 'Anchor'],
    );
    expect(groupLibraryDocuments(const <WorkspaceDoc>[]), isEmpty);
  });

  group('under kinds', () {
    final List<WorkspaceDoc> docs = <WorkspaceDoc>[
      _doc('Shop'),
      _doc('Lobby'),
      _doc('Chest', kind: WorkspaceDocKind.containerPreview),
      _doc('Our tab list', kind: WorkspaceDocKind.tablist),
    ];

    List<String> shape({Set<String> folded = const <String>{}}) => _shape(
      kindLines(docs, isOpen: (String id, int _) => !folded.contains(id)),
    );

    test('a group holds its kinds and a kind its documents', () {
      expect(shape(), <String>[
        '0g:screens',
        '1k:menu',
        '2d:Lobby',
        '2d:Shop',
        '1k:containerPreview',
        '2d:Chest',
        '0g:hud',
        '1d:Our tab list',
      ]);
    });

    test('a kind with one file on a server is a row by itself', () {
      final LibraryLine line = kindLines(
        docs,
        isOpen: (String _, int _) => true,
      ).last;
      expect(line.standsForKind, isTrue);
    });

    test('two files of such a kind are listed under it', () {
      final List<LibraryLine> lines = kindLines(<WorkspaceDoc>[
        _doc('one', kind: WorkspaceDocKind.tablist),
        _doc('two', kind: WorkspaceDocKind.tablist),
      ], isOpen: (String _, int _) => true);
      expect(_shape(lines), <String>[
        '0g:hud',
        '1k:tablist',
        '2d:one',
        '2d:two',
      ]);
    });

    test('what is folded keeps its line and its count', () {
      expect(
        shape(
          folded: <String>{
            LibraryLine.kindLine(WorkspaceDocKind.menu),
            LibraryLine.groupLine(KindGroup.hud),
          },
        ),
        <String>[
          '0g:screens',
          '1k:menu',
          '1k:containerPreview',
          '2d:Chest',
          '0g:hud',
        ],
      );
      expect(
        kindLines(docs, isOpen: (String _, int _) => false).first.count,
        3,
      );
    });
  });

  group('in folders', () {
    final List<WorkspaceFolder> folders = <WorkspaceFolder>[
      _folder('Shops'),
      _folder('Arcade'),
      _folder('Deep', parentId: 'Shops'),
    ];
    final List<WorkspaceDoc> docs = <WorkspaceDoc>[
      _doc('Market', folderId: 'Shops'),
      _doc('Vault', folderId: 'Deep'),
      _doc('Lobby'),
      _doc('Sidebar', kind: WorkspaceDocKind.scoreboard),
    ];

    List<String> shape({
      Set<String> open = const <String>{},
      String query = '',
    }) => _shape(
      folderLines(
        folders: folders,
        docs: docs,
        listed: (WorkspaceDoc doc) => libraryDocumentMatches(doc, query),
        elsewhere: (WorkspaceDoc _) => false,
        filtering: query.isNotEmpty,
        isOpen: (String id, int _) =>
            query.isNotEmpty ||
            open.contains(id.substring('library-folder-'.length)),
      ),
    );

    test('folders by title first, then the documents without one', () {
      expect(shape(), <String>[
        '0f:Arcade',
        '0f:Shops',
        '0d:Lobby',
        '0d:Sidebar',
      ]);
    });

    test('an open folder lists its folders, then its documents', () {
      expect(shape(open: <String>{'Shops', 'Deep'}), <String>[
        '0f:Arcade',
        '0f:Shops',
        '1f:Deep',
        '2d:Vault',
        '1d:Market',
        '0d:Lobby',
        '0d:Sidebar',
      ]);
    });

    test('a search drops the folders without a match', () {
      expect(shape(query: 'vault'), <String>[
        '0f:Shops',
        '1f:Deep',
        '2d:Vault',
      ]);
    });

    test('a folder with nothing but kinds of the other mode is left out', () {
      expect(
        _shape(
          folderLines(
            folders: <WorkspaceFolder>[
              _folder('Animations'),
              _folder('Empty'),
              _folder('Mixed'),
            ],
            docs: <WorkspaceDoc>[
              _doc(
                'Spin',
                kind: WorkspaceDocKind.animation,
                folderId: 'Animations',
              ),
              _doc('Glow', kind: WorkspaceDocKind.animation, folderId: 'Mixed'),
              _doc('Store', folderId: 'Mixed'),
            ],
            listed: (WorkspaceDoc _) => true,
            elsewhere: (WorkspaceDoc doc) => kindIsAdvanced(doc.kind),
            filtering: false,
            isOpen: (String _, int _) => false,
          ),
        ),
        <String>['0f:Empty', '0f:Mixed'],
      );
    });

    test('a folder inside of itself does not hang the list', () {
      expect(
        folderLines(
          folders: <WorkspaceFolder>[
            _folder('A', parentId: 'B'),
            _folder('B', parentId: 'A'),
          ],
          docs: const <WorkspaceDoc>[],
          listed: (WorkspaceDoc _) => true,
          elsewhere: (WorkspaceDoc _) => false,
          filtering: false,
          isOpen: (String _, int _) => true,
        ),
        isEmpty,
      );
    });
  });
}
