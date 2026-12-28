import '../config/field_docs.dart';
import '../l10n/hui_localizations.dart';
import '../logic/json_schema.dart';
import '../logic/validation.dart';
import 'document_editor.dart';
import 'json_path.dart';
import 'part_tree.dart';
import 'property_context.dart';
import 'rows/property_row.dart' show labelOf;
import 'rows/raw_rows.dart';
import 'specs.dart';
import 'looks.dart';

/// A setting of the open page and the problems that belong to it.
typedef PageRow = ({RowSpec spec, List<PlacedIssue> issues});

final class PageGroup {
  const PageGroup({
    required this.spec,
    required this.context,
    required this.rows,
    required this.set,
    this.cannotBeRead = false,
    this.follows = false,
  });

  final GroupSpec spec;
  final PartContext context;

  /// What the page shows of it.
  final List<PageRow> rows;

  /// How many of its settings are written in the file.
  final int set;

  /// Whether something else stands in the file where its values belong.
  final bool cannotBeRead;

  /// Whether it takes its values from the look Default.
  final bool follows;

  bool get hasProblem => rows.any((PageRow row) => row.issues.isNotEmpty);
}

/// What Properties shows of a part: the settings of the mode and the filter,
/// and which problem stands under which of them.
final class PageRows {
  const PageRows._({
    required this.groups,
    required this.loose,
    required this.all,
    required this.set,
    required this.inAdvanced,
  });

  final List<PageGroup> groups;

  /// Problems of the part that no setting shows.
  final List<HuiIssue> loose;

  /// The settings of this mode, and how many of them are written in the file.
  final int all, set;

  /// How many settings only Advanced shows.
  final int inAdvanced;

  static PageRows read(
    OpenPart part,
    PartTree tree, {
    String query = '',
    bool onlySet = false,
  }) {
    final PartContext context = part.context;
    final List<JsonPath> elsewhere = _elsewhere(part, tree);
    final List<JsonPath> here = <JsonPath>[
      for (final GroupSpec group in part.page.groups)
        for (final RowSpec row in group.rows)
          for (final JsonPath path in row.paths)
            context.root.join(group.base).join(path),
    ];
    final List<PlacedIssue> issues = <PlacedIssue>[
      for (final PlacedIssue issue in context.document.problems)
        if (context.root.contains(issue.path) &&
            (!elsewhere.any((JsonPath list) => list.contains(issue.path)) ||
                here.any((JsonPath own) => own.contains(issue.path))))
          issue,
    ];
    final List<GroupSpec> specs = <GroupSpec>[
      for (final GroupSpec group in part.page.groups)
        if (group.shownWhen?.call(groupContext(part, group)) ?? true) group,
      if (context.advanced && (part.ref.isDocument || part.isEntry))
        ?_others(part, tree, elsewhere),
    ];
    final Map<RowSpec, List<PlacedIssue>> placed = _place(part, specs, issues);
    final String wanted = query.trim().toLowerCase();
    int all = 0, set = 0, inAdvanced = 0;
    final List<PageGroup> groups = <PageGroup>[];
    for (final GroupSpec group in specs) {
      final PartContext at = groupContext(part, group);
      final Object? holder = group.base.isDocument
          ? null
          : context.value(group.base);
      if (holder != null && holder is! Map<String, Object?>) {
        groups.add(
          PageGroup(
            spec: group,
            context: at,
            rows: const <PageRow>[],
            set: 0,
            cannotBeRead: true,
          ),
        );
        continue;
      }
      final List<PageRow> rows = <PageRow>[];
      int written = 0;
      for (final RowSpec row in group.rows) {
        if (!(row.shownWhen?.call(at) ?? true)) continue;
        final List<PlacedIssue> own = placed[row] ?? const <PlacedIssue>[];
        if (!context.advanced &&
            own.isEmpty &&
            (group.advanced || row.advanced)) {
          inAdvanced++;
          continue;
        }
        final bool isSet = row.paths.any(at.isWritten);
        all++;
        if (isSet) {
          set++;
          written++;
        } else if (onlySet) {
          continue;
        }
        if (wanted.isNotEmpty && !_fits(at, row, wanted)) continue;
        rows.add((spec: row, issues: own));
      }
      if (rows.isEmpty) continue;
      groups.add(
        PageGroup(
          spec: group,
          context: at,
          rows: rows,
          set: written,
          follows: group.follows != null && written == 0,
        ),
      );
    }
    return PageRows._(
      groups: groups,
      loose: <HuiIssue>[
        // Default shares the document with the page of the document, which
        // shows the others.
        for (final PlacedIssue issue
            in _isDefault(part) && context.root.isDocument
                ? const <PlacedIssue>[]
                : issues)
          if (!placed.values.any(
            (List<PlacedIssue> own) => own.any(
              (PlacedIssue other) => identical(other.issue, issue.issue),
            ),
          ))
            issue.issue,
      ],
      all: all,
      set: set,
      inAdvanced: inAdvanced,
    );
  }

  /// The group that shows [path], a place in the document.
  static GroupSpec? groupOf(OpenPart part, JsonPath path) {
    GroupSpec? found;
    int length = -1;
    for (final GroupSpec group in part.page.groups) {
      final PartContext at = groupContext(part, group);
      for (final RowSpec row in group.rows) {
        for (final JsonPath own in row.paths) {
          final JsonPath place = at.root.join(own);
          if (place.text.length > length && place.contains(path)) {
            found = group;
            length = place.text.length;
          }
        }
      }
    }
    return found;
  }

  /// The group that shows the name of [part], and the id of its field.
  static ({GroupSpec group, String field})? nameOf(OpenPart part) {
    for (final GroupSpec group in part.page.groups) {
      final PartContext at = groupContext(part, group);
      if (group.advanced && !at.advanced) continue;
      for (final RowSpec row in group.rows) {
        if (row.advanced && !at.advanced) continue;
        final String? field = row.nameField(at);
        if (field != null) return (group: group, field: field);
      }
    }
    return null;
  }

  /// A problem belongs to the setting whose place lies nearest above it.
  static Map<RowSpec, List<PlacedIssue>> _place(
    OpenPart part,
    List<GroupSpec> groups,
    List<PlacedIssue> issues,
  ) {
    final Map<RowSpec, List<PlacedIssue>> placed =
        Map<RowSpec, List<PlacedIssue>>.identity();
    if (issues.isEmpty) return placed;
    final List<(JsonPath, RowSpec)> places = <(JsonPath, RowSpec)>[
      for (final GroupSpec group in groups)
        if (groupContext(part, group) case final PartContext at)
          for (final RowSpec row in group.rows)
            if (row.shownWhen?.call(at) ?? true)
              for (final JsonPath path in row.paths) (at.root.join(path), row),
    ];
    for (final PlacedIssue issue in issues) {
      RowSpec? nearest;
      int length = -1;
      for (final (JsonPath place, RowSpec row) in places) {
        if (place.text.length > length && place.contains(issue.path)) {
          nearest = row;
          length = place.text.length;
        }
      }
      if (nearest != null) {
        placed.putIfAbsent(nearest, () => <PlacedIssue>[]).add(issue);
      }
    }
    return placed;
  }

  static bool _fits(PropertyContext context, RowSpec row, String wanted) {
    if (labelOf(context, row).toLowerCase().contains(wanted)) return true;
    for (final JsonPath path in row.paths) {
      if (path.text.toLowerCase().contains(wanted)) return true;
    }
    final GlossJsonField? field = context.field(row.path);
    final String? help = row.help ?? field?.docKey;
    final String? body =
        (help == null ? null : huiFieldDoc(help)?.body) ??
        (field == null || field.summary.isEmpty
            ? null
            : huiText(field.summary));
    if (body?.toLowerCase().contains(wanted) ?? false) return true;
    for (final (PropertyContext at, RowSpec inner) in row.inside(context)) {
      if ((at.advanced || !inner.advanced) &&
          (inner.shownWhen?.call(at) ?? true) &&
          _fits(at, inner, wanted)) {
        return true;
      }
    }
    return false;
  }

  static bool _isDefault(OpenPart part) =>
      part.group != null && part.ref.key == LookSpec.defaultKey;

  /// Places below the part that have a page of their own, from the document.
  static List<JsonPath> _elsewhere(OpenPart part, PartTree tree) {
    final JsonPath root = part.context.root;
    final KindSpec spec = tree.spec;
    return <JsonPath>[
      // Several entries at once: each of them has a page of its own.
      if (spec.unlisted.contains(part.group)) root,
      for (final PartGroup group
          in part.group?.below ?? const <PartGroup>[]) ...<JsonPath>[
        root.join(group.list),
        if (group.entries != null)
          for (final PartEntry entry in PartTree.entriesOf(group, part.context))
            if (!entry.path.isDocument) root.join(entry.path),
      ],
      // Default stands in a block of the document whose other settings are on
      // the page of the document.
      if (_isDefault(part) && part.ref.within == null && !root.isDocument)
        for (final GroupSpec group in spec.page.groups)
          for (final RowSpec row in group.rows)
            for (final JsonPath path in row.paths) group.base.join(path),
      if (part.ref.isDocument || (_isDefault(part) && part.ref.within == null))
        for (final PartGroup group in spec.groups) ...<JsonPath>[
          if (!group.list.isDocument) group.list,
          if (group.entries != null && part.ref.isDocument)
            for (final PartEntry entry in PartTree.entriesOf(
              group,
              tree.document,
            ))
              if (!entry.path.isDocument) entry.path,
        ],
      if (part.ref.isDocument)
        if (spec.looks case final LookSpec looks)
          if (!looks.defaults.isDocument) looks.defaults,
    ];
  }

  /// Keys that the editor writes itself, or that the header shows.
  static const Set<String> _own = <String>{'schemaVersion', 'revision', 'id'};

  /// The keys of the part that nothing describes.
  static GroupSpec? _others(
    OpenPart part,
    PartTree tree,
    List<JsonPath> elsewhere,
  ) {
    final PartContext context = part.context;
    final List<JsonPath> known = <JsonPath>[
      for (final GroupSpec group in part.page.groups)
        for (final RowSpec row in group.rows)
          for (final JsonPath path in row.paths) group.base.join(path),
      ...part.page.known,
      for (final JsonPath place in elsewhere) ?place.from(context.root),
      if (part.ref.isDocument)
        for (final PartGroup group in tree.spec.groups)
          for (final PartGroup below in group.below)
            if (tree.spec.looks case final LookSpec looks)
              looks.defaultRoot.join(below.list),
    ];
    final List<JsonPath> found = <JsonPath>[];
    void look(JsonPath at) {
      final Object? value = context.value(at);
      if (value is! Map<String, Object?>) return;
      for (final String name in value.keys) {
        if (at.isDocument && _own.contains(name)) continue;
        final JsonPath path = at.key(name);
        if (known.any((JsonPath other) => other.contains(path))) continue;
        if (known.any((JsonPath other) => path.contains(other)) &&
            context.value(path) is Map<String, Object?>) {
          look(path);
        } else if (context.isWritten(path)) {
          found.add(path);
        }
      }
    }

    look(JsonPath.document);
    return found.isEmpty
        ? null
        : GroupSpec(
            id: 'other',
            label: const Words('Other keys'),
            advanced: true,
            rows: <RowSpec>[
              for (final JsonPath path in found)
                RawRow(path, Words(path.text), advanced: true),
            ],
          );
  }
}
