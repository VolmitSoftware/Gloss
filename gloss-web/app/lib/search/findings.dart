import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show ArcaneGlyph;

import '../commands/command.dart';
import '../commands/key_table.dart' show Shortcut;
import '../config/kind_groups.dart';
import '../doctype/doctype.dart';
import '../library/library_list.dart';
import '../property/page_rows.dart';
import '../property/part_tree.dart';
import '../property/rows/property_row.dart' show labelOf;
import '../property/rows/raw_rows.dart' show FactRow;
import '../property/specs.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/workspace.dart';
import 'palette_filter.dart';

/// The lists of Search, in their order. A list draws [first] rows before
/// anything is typed, and [share] while others need the room too.
enum FindingGroup {
  documents(Words('Documents'), first: 8, share: 24),
  parts(Words('Contents'), first: 8, share: 12),
  settings(Words('Properties'), first: 0, share: 12),
  commands(Words('Commands'), first: 44, share: 12);

  const FindingGroup(this.label, {required this.first, required this.share});

  final Words label;
  final int first, share;
}

/// Something that Search opens or does.
final class Finding {
  Finding(
    this.group,
    this.label,
    this.run, {
    this.icon,
    this.detail = '',
    this.shortcut,
    String also = '',
  }) : _label = label.toLowerCase(),
       _words = '$label $detail $also'.toLowerCase();

  final FindingGroup group;
  final String label;

  /// Where it belongs, such as its kind or its group.
  final String detail;
  final ArcaneGlyph? icon;
  final Shortcut? shortcut;
  final void Function() run;

  final String _label, _words;

  /// A name that starts with what was typed comes before one that has it
  /// somewhere, and those come before what was found by other words.
  int _rank(String query) => _label.startsWith(query)
      ? 0
      : _label.contains(query)
      ? 1
      : 2;
}

final class SearchResults {
  const SearchResults(this.rows, this.more);

  /// What is drawn, group after group.
  final List<Finding> rows;

  /// How much else was found.
  final int more;
}

/// Everything that Search can find, collected once while it is open.
final class SearchIndex {
  SearchIndex(this._all);

  factory SearchIndex.of(EditorSession session) => SearchIndex(<Finding>[
    ..._documents(session),
    ..._parts(session),
    ..._settings(session),
    ..._commands(session),
  ]);

  final List<Finding> _all;

  /// Rows that are drawn at most.
  static const int limit = 60;

  SearchResults find(String query) {
    final List<String> terms = paletteTerms(query);
    final String whole = terms.join(' ');
    final Map<FindingGroup, List<Finding>> found =
        <FindingGroup, List<Finding>>{
          for (final FindingGroup group in FindingGroup.values)
            group: <Finding>[],
        };
    int count = 0;
    for (final Finding one in _all) {
      if (!paletteMatches(one._words, terms)) continue;
      found[one.group]!.add(one);
      count++;
    }
    final Map<FindingGroup, int> taken = <FindingGroup, int>{
      for (final FindingGroup group in FindingGroup.values)
        group: math.min(
          found[group]!.length,
          terms.isEmpty ? group.first : group.share,
        ),
    };
    if (terms.isNotEmpty) {
      int room = limit - taken.values.reduce((int a, int b) => a + b);
      for (final FindingGroup group in FindingGroup.values) {
        final int more = math.min(room, found[group]!.length - taken[group]!);
        taken[group] = taken[group]! + more;
        room -= more;
      }
    }
    final List<Finding> rows = <Finding>[
      for (final FindingGroup group in FindingGroup.values)
        ...(terms.isEmpty ? found[group]! : _ranked(found[group]!, whole)).take(
          taken[group]!,
        ),
    ];
    return SearchResults(rows, count - rows.length);
  }

  static List<Finding> _ranked(List<Finding> found, String query) => <Finding>[
    for (int rank = 0; rank < 3; rank++)
      for (final Finding one in found)
        if (one._rank(query) == rank) one,
  ];

  static List<Finding> _documents(EditorSession session) {
    final OpenWorkspace? open = session.open;
    if (open == null) return const <Finding>[];
    final Workspace workspace = open.workspace;
    final String? previous = open.previous?.id;
    final List<WorkspaceDoc> docs =
        <WorkspaceDoc>[
          for (final WorkspaceDoc doc in workspace.docs)
            if (listedInMode(doc, advanced: session.advanced)) doc,
        ]..sort((WorkspaceDoc a, WorkspaceDoc b) {
          // The way back comes first, and what is open already last.
          int place(WorkspaceDoc doc) => doc.id == previous
              ? 0
              : doc.id == workspace.activeId
              ? 2
              : 1;
          final int order = place(a).compareTo(place(b));
          return order != 0 ? order : compareLibraryDocuments(a, b);
        });
    return <Finding>[
      for (final WorkspaceDoc doc in docs)
        Finding(
          FindingGroup.documents,
          doc.title,
          () => session.documents.open(doc.id),
          icon: DocumentTypeRegistry.of(doc.kind).railIcon(),
          detail: kindSingular(doc.kind),
          also:
              '${doc.runtimeId} ${kindLabel(doc.kind)} '
              '${folderPath(workspace, doc.folderId)}',
        ),
    ];
  }

  static List<Finding> _parts(EditorSession session) {
    final PartTree? tree = session.parts;
    if (tree == null) return const <Finding>[];
    final List<Finding> found = <Finding>[];
    void collect(PartGroup group, OpenPart? within) {
      final String above = within == null ? '' : '${within.line.name} / ';
      for (final OpenPart part in tree.entries(group, within: within)) {
        final PartLine line = part.line;
        found.add(
          Finding(
            FindingGroup.parts,
            line.name,
            () => session.editPart(part.ref),
            icon: line.icon?.call(),
            detail: '$above${group.label.text}',
            also: line.note ?? '',
          ),
        );
        for (final PartGroup below in group.below) {
          collect(below, part);
        }
      }
    }

    for (final PartGroup group in tree.groups) {
      collect(group, null);
    }
    return found;
  }

  /// The settings of the open part that this mode shows.
  static List<Finding> _settings(EditorSession session) {
    final PartTree? tree = session.parts;
    final OpenPart? part = session.openPart;
    if (tree == null || part == null) return const <Finding>[];
    return <Finding>[
      for (final PageGroup group in PageRows.read(part, tree).groups)
        for (final PageRow row in group.rows)
          // A fact has no place that could be shown.
          if (row.spec is! FactRow)
            Finding(
              FindingGroup.settings,
              labelOf(group.context, row.spec),
              () {
                session.editPart(part.ref);
                session.ui.openPart(
                  part.ref,
                  reveal: group.context.root.join(row.spec.path),
                );
              },
              detail: group.spec.label.text,
              also: row.spec.path.text,
            ),
    ];
  }

  static List<Finding> _commands(EditorSession session) => <Finding>[
    for (final Command command in session.commands.all)
      Finding(
        FindingGroup.commands,
        command.label,
        command.run,
        icon: command.icon?.call(),
        detail: command.group.label.text,
        shortcut: command.shortcut,
        also: command.also,
      ),
  ];
}
