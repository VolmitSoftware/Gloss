/// The lines of Contents: the document itself, its lists and what lies in
/// them, read from the description of its kind.
library;

import '../config/kind_groups.dart';
import '../property/json_path.dart';
import '../property/part_tree.dart';
import '../property/property_context.dart';
import '../property/specs.dart';

enum ContentsLineKind { document, group, part, settings, advanced }

final class ContentsLine {
  const ContentsLine._(
    this.type,
    this.id,
    this.name, {
    this.depth = 0,
    this.group,
    this.within,
    this.part,
    this.settings,
    this.open,
    this.count = 0,
  });

  final ContentsLineKind type;
  final String id, name;
  final int depth;

  /// The list that a heading stands over, or that a part lies in.
  final PartGroup? group;

  /// The look whose list it is.
  final OpenPart? within;

  /// The document or the part that a press opens.
  final OpenPart? part;

  /// The settings of a document without parts.
  final GroupSpec? settings;

  /// Whether the lines under it show. Null for a line without any.
  final bool? open;
  final int count;

  static const String documentId = 'contents-document';
  static const String advancedId = 'contents-advanced';
  static String partId(PartRef ref) => 'contents-part-$ref';

  /// The lines that a document of this kind folds by themselves.
  static String groupId(KindSpec spec, PartGroup group) =>
      'contents-${spec.kind.name}-${group.id}';
}

/// Every line of the document of [parts]. [isOpen] answers null for one that
/// nobody has folded or opened yet; [shown] is the part that is open.
List<ContentsLine> contentsLines(
  PartTree parts, {
  required PartRef shown,
  required bool? Function(String id) isOpen,
}) => _Lines(parts, shown, isOpen).all();

final class _Lines {
  _Lines(this.parts, this.shown, this.isOpen);

  final PartTree parts;
  final PartRef shown;
  final bool? Function(String id) isOpen;
  final List<ContentsLine> _lines = <ContentsLine>[];

  KindSpec get spec => parts.spec;
  bool get advanced => parts.document.advanced;

  List<ContentsLine> all() {
    _lines.add(
      ContentsLine._(
        ContentsLineKind.document,
        ContentsLine.documentId,
        kindSingular(spec.kind),
        part: parts.whole,
      ),
    );
    if (spec.groups.isEmpty) {
      _settings();
      return _lines;
    }
    if (spec.looks case final LookSpec looks when looks.below.isNotEmpty) {
      final OpenPart look = _openLook(looks);
      for (final PartGroup group in looks.below) {
        if (advanced || !group.advanced) _group(group, within: look);
      }
    }
    for (final PartGroup group in parts.groups) {
      _group(group);
    }
    int hidden = 0;
    for (final PartGroup group in <PartGroup>[
      ...?spec.looks?.below,
      ...spec.groups,
    ]) {
      if (group.advanced && !advanced) {
        hidden += parts.entries(group).length;
      }
    }
    if (hidden > 0) {
      _lines.add(
        ContentsLine._(
          ContentsLineKind.advanced,
          ContentsLine.advancedId,
          '',
          count: hidden,
        ),
      );
    }
    return _lines;
  }

  /// The look whose own lists show: the open one, or Default.
  OpenPart _openLook(LookSpec looks) {
    PartRef? ref = shown;
    while (ref != null && ref.group != looks.id) {
      ref = ref.within;
    }
    return parts.find(ref ?? PartRef(looks.id, LookSpec.defaultKey)) ??
        parts.find(PartRef(looks.id, LookSpec.defaultKey))!;
  }

  void _group(PartGroup group, {OpenPart? within}) {
    final List<OpenPart> entries = parts.entries(group, within: within);
    // A list that nobody can add to has nothing to say while it is empty.
    if (entries.isEmpty && group.add.isEmpty) return;
    final String id = ContentsLine.groupId(spec, group);
    final bool open = isOpen(id) ?? true;
    final bool other = within != null && within.ref.key != LookSpec.defaultKey;
    _lines.add(
      ContentsLine._(
        ContentsLineKind.group,
        id,
        other ? '${group.label.text}, ${within.line.name}' : group.label.text,
        group: group,
        within: within,
        open: open,
        count: entries.length,
      ),
    );
    if (!open) return;
    final bool nests = !identical(group.id, spec.looks?.id);
    for (final OpenPart part in entries) {
      _part(part, 1, within: within, nests: nests);
    }
  }

  void _part(
    OpenPart part,
    int depth, {
    OpenPart? within,
    required bool nests,
  }) {
    final PartGroup group = part.group!;
    final List<PartGroup> below = <PartGroup>[
      if (nests)
        for (final PartGroup each in group.below)
          if (advanced || !each.advanced) each,
    ];
    final String id = ContentsLine.partId(part.ref);
    final int count = <int>[
      for (final PartGroup each in below)
        parts.entries(each, within: part).length,
    ].fold(0, (int sum, int next) => sum + next);
    final bool? open = below.isEmpty || count == 0
        ? null
        : isOpen(id) ?? _leadsToShown(part.ref);
    _lines.add(
      ContentsLine._(
        ContentsLineKind.part,
        id,
        part.line.name,
        depth: depth,
        group: group,
        within: within,
        part: part,
        open: open,
        count: count,
      ),
    );
    if (open != true) return;
    for (final PartGroup each in below) {
      for (final OpenPart inner in parts.entries(each, within: part)) {
        _part(inner, depth + 1, within: part, nests: true);
      }
    }
  }

  bool _leadsToShown(PartRef ref) {
    for (PartRef? part = shown; part != null; part = part.within) {
      if (part == ref) return true;
    }
    return false;
  }

  void _settings() {
    int hidden = 0;
    for (final GroupSpec group in spec.page.groups) {
      final PropertyContext context = groupContext(parts.whole, group);
      if (!(group.shownWhen?.call(context) ?? true)) continue;
      if (group.advanced && !advanced) {
        hidden++;
        continue;
      }
      _lines.add(
        ContentsLine._(
          ContentsLineKind.settings,
          'contents-settings-${group.id}',
          group.label.text,
          settings: group,
          part: parts.whole,
        ),
      );
    }
    if (hidden > 0) {
      _lines.add(
        ContentsLine._(
          ContentsLineKind.advanced,
          ContentsLine.advancedId,
          '',
          count: hidden,
        ),
      );
    }
  }
}

/// Every place of the document that [group] of [part] shows.
Iterable<JsonPath> placesOf(OpenPart part, GroupSpec group) sync* {
  final JsonPath base = part.context.root.join(group.base);
  for (final RowSpec row in group.rows) {
    for (final JsonPath path in row.paths) {
      yield base.join(path);
    }
  }
}

/// Where the line at [from] lands when a list without it and without what
/// lies under it takes it at [to]: its new place in the file, or null when
/// that is no place of its own list.
int? landingOf(List<ContentsLine> lines, int from, int to) {
  final ContentsLine line = lines[from];
  final OpenPart? part = line.part;
  final PartGroup? group = line.group;
  if (line.type != ContentsLineKind.part ||
      part == null ||
      group == null ||
      !group.ordered ||
      !part.isEntry) {
    return null;
  }
  final JsonPath? list = part.context.root.parent;
  if (list == null || part.context.root.last is! int) return null;
  int end = from + 1;
  while (end < lines.length && lines[end].depth > line.depth) {
    end++;
  }
  final List<ContentsLine> rest = <ContentsLine>[
    ...lines.take(from),
    ...lines.skip(end),
  ];
  if (to < 1 || to > rest.length) return null;
  // It cannot land between a part and what lies under that part.
  if (to < rest.length && rest[to].depth > line.depth) return null;
  bool isSibling(ContentsLine other) =>
      other.part != null &&
      other.part!.isEntry &&
      other.group?.id == group.id &&
      other.part!.context.root.parent == list;
  int? first;
  int before = 0;
  int? firstPlace, lastPlace;
  for (final (int index, ContentsLine other) in rest.indexed) {
    if (!isSibling(other)) continue;
    final int number = other.part!.context.root.last! as int;
    first = first == null || number < first ? number : first;
    firstPlace ??= index;
    lastPlace = index;
    if (index < to) before++;
  }
  if (firstPlace == null || lastPlace == null) return null;
  if (to < firstPlace) return null;
  int last = lastPlace + 1;
  while (last < rest.length && rest[last].depth > line.depth) {
    last++;
  }
  if (to > last) return null;
  final int own = part.context.root.last! as int;
  return (own < first! ? own : first) + before;
}
