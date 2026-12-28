import '../l10n/hui_localizations.dart';
import 'json_path.dart';
import 'property_context.dart';
import 'specs.dart';

/// A part with the place it has and the settings it shows.
final class OpenPart {
  const OpenPart({
    required this.ref,
    required this.context,
    required this.page,
    this.group,
    this.holder,
  });

  final PartRef ref;
  final PartContext context;
  final PageSpec page;

  /// Null for the document itself.
  final PartGroup? group;

  /// The document, or the look that the part belongs to.
  final PartContext? holder;

  /// Whether it can be copied, moved and deleted.
  bool get isEntry =>
      group != null && !group!.fixed && ref.key != LookSpec.defaultKey;

  PartLine get line => group!.line(context);
}

/// The parts of one document as Contents, Properties, Problems and Search see
/// them.
///
/// ```dart
/// final PartTree parts = PartTree(spec, PartContext.document(session, workspace));
/// final OpenPart open = parts.resolve(session.ui.part);
/// ```
///
/// It reads the document when it is asked and keeps nothing.
final class PartTree {
  const PartTree(this.spec, this.document);

  final KindSpec spec;
  final PartContext document;

  /// The groups that this mode lists.
  List<PartGroup> get groups => <PartGroup>[
    for (final PartGroup group in spec.groups)
      if (document.advanced || !group.advanced) group,
  ];

  OpenPart get whole =>
      OpenPart(ref: PartRef.document, context: document, page: spec.page);

  /// The parts of [group], in the look [within] when it is a list of a look.
  List<OpenPart> entries(PartGroup group, {OpenPart? within}) {
    final PartContext holder = within?.context ?? document;
    return <OpenPart>[
      for (final PartEntry entry in entriesOf(group, holder))
        _part(group, entry, within),
    ];
  }

  OpenPart _part(PartGroup group, PartEntry entry, OpenPart? within) {
    final PartContext holder = within?.context ?? document;
    final PartRef ref = PartRef(group.id, entry.key, within: within?.ref);
    final PartContext context = holder.at(
      holder.root.join(entry.path),
      part: ref,
    );
    return OpenPart(
      ref: ref,
      context: context,
      page: group.page(context),
      group: group,
      holder: holder,
    );
  }

  /// The part of [ref]. The document itself when it is gone, or when its
  /// group belongs to another kind.
  OpenPart resolve(PartRef ref) => find(ref) ?? whole;

  /// The names in the list that [ref] belongs to, in their order.
  List<String> namesBeside(PartRef ref) {
    final OpenPart? within = switch (ref.within) {
      final PartRef above => find(above),
      null => null,
    };
    if (ref.isDocument || ref.within != null && within == null) {
      return const <String>[];
    }
    final List<PartGroup> groups = within == null
        ? <PartGroup>[...spec.groups, ...spec.unlisted]
        : within.group?.below ?? const <PartGroup>[];
    return <String>[
      for (final PartGroup group in groups)
        if (group.id == ref.group)
          for (final PartEntry entry in entriesOf(
            group,
            within?.context ?? document,
          ))
            entry.key,
    ];
  }

  OpenPart? find(PartRef ref) {
    if (ref.isDocument) return whole;
    OpenPart? within;
    List<PartGroup> groups = <PartGroup>[...spec.groups, ...spec.unlisted];
    if (ref.within case final PartRef above) {
      within = find(above);
      if (within == null) return null;
      groups = within.group?.below ?? const <PartGroup>[];
    }
    for (final PartGroup group in groups) {
      if (group.id != ref.group) continue;
      final PartContext holder = within?.context ?? document;
      for (final PartEntry entry in entriesOf(group, holder)) {
        if (entry.key == ref.key) return _part(group, entry, within);
      }
    }
    return null;
  }

  /// The innermost part that [path] of the document belongs to.
  OpenPart partAt(JsonPath path) => _partAt(path, spec.groups, null) ?? whole;

  OpenPart? _partAt(JsonPath path, List<PartGroup> groups, OpenPart? within) {
    OpenPart? found;
    for (final PartGroup group in groups) {
      for (final OpenPart part in entries(group, within: within)) {
        final JsonPath root = part.context.root;
        final bool shares =
            part.ref.key == LookSpec.defaultKey || root.isDocument;
        final OpenPart? inner = root.contains(path)
            ? _partAt(path, group.below, part)
            : null;
        if (inner != null) return inner;
        // Default has the whole document for its place, and so has a collection
        // of the presets. Only their values count as their own.
        final bool own = shares
            ? part.page.groups.any(
                (GroupSpec group) => group.rows.any(
                  (RowSpec row) => row.paths.any(
                    (JsonPath below) =>
                        root.join(group.base).join(below).contains(path),
                  ),
                ),
              )
            : root.contains(path);
        // A component stands inside the look that it belongs to, and the page
        // of the component shows more of it.
        if (own &&
            (found == null ||
                root.steps.length > found.context.root.steps.length)) {
          found = part;
        }
      }
    }
    return found;
  }

  static List<PartEntry> entriesOf(PartGroup group, PropertyContext holder) {
    if (group.entries
        case final List<PartEntry> Function(PropertyContext) entries) {
      return entries(holder);
    }
    final Object? list = holder.value(group.list);
    if (list is Map<String, Object?>) {
      return <PartEntry>[
        for (final String name in list.keys)
          (key: name, path: group.list.key(name)),
      ];
    }
    if (list is! List<Object?>) return const <PartEntry>[];
    final Set<String> seen = <String>{};
    return <PartEntry>[
      for (final (int index, Object? value) in list.indexed)
        (
          // Two entries can have the same id while somebody types.
          key: switch (value) {
            {'id': final String id} when id.isNotEmpty && seen.add(id) => id,
            _ => '$index',
          },
          path: group.list.at(index),
        ),
    ];
  }
}

/// The context that the rows of [group] are drawn for.
PartContext groupContext(OpenPart part, GroupSpec group) {
  final PartContext context = part.context;
  if (group.base.isDocument && group.model == null) return context;
  return context.at(
    context.root.join(group.base),
    modelPath: group.model ?? context.modelPath.join(group.base),
  );
}

/// What Contents and the "..." menu do with a part. Each is one undo step.
extension PartEdits on PartTree {
  /// Adds a part and opens it. False when nothing was added.
  bool add(PartGroup group, PartAdd what, {OpenPart? within}) {
    final PartContext holder = within?.context ?? document;
    final String? key;
    if (what.run case final String? Function(PropertyContext) run) {
      key = run(holder);
    } else {
      final Object? list = holder.value(group.list);
      final JsonPath place = holder.root.join(group.list);
      final Object? value = what.make!(holder);
      final String? name = what.name?.call(holder);
      final String? problem;
      if (name != null) {
        problem = holder.document.write(
          place.key(name),
          value,
          step: 'add part',
        );
        key = name;
      } else {
        final int at = list is List<Object?> ? list.length : 0;
        problem = holder.document.insert(place, at, value, step: 'add part');
        key = _keyAt(group, holder, at);
      }
      if (!_done(problem)) return false;
    }
    if (key == null) return false;
    document.session.ui.openPart(PartRef(group.id, key, within: within?.ref));
    return true;
  }

  void duplicate(OpenPart part) {
    final PartGroup group = part.group!;
    final PartContext holder = part.holder!;
    final Object? value = part.context.value(JsonPath.document);
    final JsonPath root = part.context.root;
    final Set<String> taken = <String>{
      for (final PartEntry entry in PartTree.entriesOf(group, holder))
        entry.key,
    };
    final Object? last = root.last;
    final String key;
    final String? problem;
    if (last is int) {
      Object? copy = value;
      if (value case {'id': final String id}) {
        copy = <String, Object?>{
          ...value as Map<String, Object?>,
          'id': nextName(id, taken),
        };
      }
      problem = holder.document.insert(
        root.parent!,
        last + 1,
        copy,
        step: 'duplicate part',
      );
      key = _keyAt(group, holder, last + 1) ?? '';
    } else {
      final String? name = group.copyName == null
          ? nextName('$last', taken)
          : group.copyName!(part.context, taken);
      if (name == null) return;
      key = name;
      problem = holder.document.write(
        root.parent!.key(key),
        value,
        step: 'duplicate part',
      );
    }
    if (_done(problem)) {
      document.session.ui.openPart(
        PartRef(group.id, key, within: part.ref.within),
      );
    }
  }

  /// Deletes at once; the answer has Undo.
  void delete(OpenPart part) {
    final String name = part.line.name;
    if (!_done(
      part.context.document.remove(part.context.root, step: 'delete part'),
    )) {
      return;
    }
    if (document.session.ui.part == part.ref) {
      document.session.ui.openPart(part.ref.within ?? PartRef.document);
    }
    document.session.messages.undoStep(
      huiText('Deleted {name}', <String, Object?>{'name': name}),
      document.workspace.store,
    );
  }

  /// Moves [part] in its list. [to] is its place after the move.
  bool move(OpenPart part, int to) {
    final Object? from = part.context.root.last;
    if (from is! int || !part.group!.ordered) return false;
    return _done(
      part.context.document.move(
        part.context.root.parent!,
        from,
        to,
        step: 'move part',
      ),
    );
  }

  String? _keyAt(PartGroup group, PropertyContext holder, int index) {
    for (final PartEntry entry in PartTree.entriesOf(group, holder)) {
      if (entry.path.last == index) return entry.key;
    }
    return null;
  }

  bool _done(String? problem) {
    if (problem == null) return true;
    document.session.messages.problem(problem);
    return false;
  }
}

/// `night` becomes `night-2`, `slot-03` becomes `slot-04`.
String nextName(String name, Set<String> taken) {
  final RegExpMatch? match = RegExp(r'^(.*?)(\d+)$').firstMatch(name);
  final String stem = match == null ? '$name-' : match.group(1)!;
  final int width = match?.group(2)!.length ?? 1;
  int number = match == null ? 2 : int.parse(match.group(2)!) + 1;
  while (taken.contains('$stem${'$number'.padLeft(width, '0')}')) {
    number++;
  }
  return '$stem${'$number'.padLeft(width, '0')}';
}

/// What the menu of the parts calls the document itself.
String wholeName(PartTree parts) => huiText('Document');
