/// How a kind of document is described: its parts, its pages and its rows.
///
/// A kind writes these down once in `kinds/<kind>/<kind>_spec.dart`. Contents,
/// Properties, Search, Problems, reset, undo names and Simple or Advanced all
/// read the same description.
library;

import 'package:arcane_ui/arcane_ui.dart' show IconData, Widget;

import '../l10n/hui_localizations.dart';
import '../l10n/words.dart';
import '../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'json_path.dart';
import 'looks.dart';
import 'property_context.dart';

export '../l10n/words.dart';

abstract class KindSpec {
  const KindSpec();

  WorkspaceDocKind get kind;

  /// The page of the document itself.
  PageSpec get page;
  List<PartGroup> get parts => const <PartGroup>[];
  LookSpec? get looks => null;

  Widget stage(PropertyContext context);
  Widget? play(PropertyContext context) => null;

  /// What the dock shows beside Play. In a window without a dock it is a tab
  /// of its own.
  DockPage? get playPage => null;

  /// Pages of the dock beside Properties while Design shows.
  List<DockPage> get dockPages => const <DockPage>[];
  List<SampleRow> get sampleRows => const <SampleRow>[];

  /// What stands for the names in a text of [part], for the drawings beside
  /// its field: the same as on the stage.
  GlossTextExpressionSamples textSamples(PropertyContext part) =>
      part.session.sample.texts(names: part.workspace.store.workspaceNames);

  /// Parts that can be open and that Contents does not list, such as several
  /// components at once.
  List<PartGroup> get unlisted => const <PartGroup>[];

  /// Called when a part was opened, for kinds whose store keeps a selection
  /// of its own.
  void onOpen(OpenWorkspace workspace, PartRef part) {}

  /// The other way round: the part that the selection of the store stands
  /// for now. Null leaves [open] as it is.
  PartRef? selected(OpenWorkspace workspace, PartRef open) => null;

  /// The groups of [document]: looks first, then the others in their order.
  List<PartGroup> get groups => <PartGroup>[
    if (looks case final LookSpec looks) looks.group,
    ...parts,
  ];
}

/// Which part of a document is open.
///
/// [group] is the id of its [PartGroup] and [key] the `id` of the entry, its
/// name in a map, or its place. A part of a look says in [within] which look.
final class PartRef {
  const PartRef(this.group, this.key, {this.within});

  static const PartRef document = PartRef('', '');

  final String group;
  final String key;
  final PartRef? within;

  bool get isDocument => group.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is PartRef &&
      other.group == group &&
      other.key == key &&
      other.within == within;

  @override
  int get hashCode => Object.hash(group, key, within);

  @override
  String toString() =>
      '${within == null ? '' : '$within/'}${isDocument ? 'document' : '$group:$key'}';
}

/// One entry of a [PartGroup]: its key and where it stands.
typedef PartEntry = ({String key, JsonPath path});

/// A list of parts in Contents.
final class PartGroup {
  const PartGroup({
    required this.id,
    required this.label,
    required this.list,
    required this.page,
    this.line = PartLine.of,
    this.entries,
    this.add = const <PartAdd>[],
    this.actions = const <PartAction>[],
    this.ordered = true,
    this.advanced = false,
    this.fixed = false,
    this.below = const <PartGroup>[],
    this.jsonOf,
    this.copyName,
  });

  final String id;
  final Words label;

  /// Seen from the document, or from the look when the group is one of
  /// [LookSpec.below].
  final JsonPath list;

  /// What "+" offers. One entry is a button, several are a menu.
  final List<PartAdd> add;

  /// More entries of the "..." menu of a part.
  final List<PartAction> actions;
  final PartLine Function(PropertyContext part) line;
  final PageSpec Function(PropertyContext part) page;

  /// Whether the order in the file counts, so that parts can be moved.
  final bool ordered;
  final bool advanced;

  /// Parts that always exist, such as Join and Leave: no add, no delete.
  final bool fixed;
  final List<PartGroup> below;

  /// The entries when they are not the ones of the list or map at [list].
  final List<PartEntry> Function(PropertyContext holder)? entries;

  /// What Copy JSON takes when it is not the value at the place of the part.
  final Object? Function(PropertyContext part)? jsonOf;

  /// The name of a copy in a map whose names follow a rule of their own, such
  /// as one character. Null when no name is left; it says so itself.
  final String? Function(PropertyContext part, Set<String> taken)? copyName;
}

/// How a part looks in a list.
final class PartLine {
  const PartLine(
    this.name, {
    this.note,
    this.icon,
    this.leading,
    this.muted = false,
  });

  final String name;

  /// A second, quiet text.
  final String? note;
  final IconData? icon;

  /// Takes the place of [icon].
  final Widget? leading;

  /// For parts that are switched off.
  final bool muted;

  /// The name of the entry in the file, or its place.
  static PartLine of(PropertyContext part) => PartLine(partName(part));
}

/// The `id`, the name in a map, or "Entry 3".
String partName(PropertyContext part) {
  final Object? value = part.value(JsonPath.document);
  if (value case {'id': final String id} when id.isNotEmpty) return id;
  final Object? last = part.root.last;
  return last is int
      ? huiText('Entry {number}', <String, Object?>{'number': last + 1})
      : '${last ?? ''}';
}

/// One way to add a part.
final class PartAdd {
  /// Puts what [make] answers at the end of the list, or under [name] in a
  /// map, and opens it.
  const PartAdd(
    this.label, {
    required Object? Function(PropertyContext holder) this.make,
    this.name,
    this.icon,
    this.advanced = false,
  }) : run = null;

  /// Adds it by itself and answers the key of the new part, or null when
  /// nothing was added.
  const PartAdd.by(
    this.label, {
    required String? Function(PropertyContext holder) this.run,
    this.icon,
    this.advanced = false,
  }) : make = null,
       name = null;

  final Words label;
  final Object? Function(PropertyContext holder)? make;
  final String Function(PropertyContext holder)? name;
  final String? Function(PropertyContext holder)? run;
  final IconData? icon;
  final bool advanced;
}

/// An entry in the "..." menu of a part.
final class PartAction {
  const PartAction(
    this.label,
    this.run, {
    this.icon,
    this.advanced = false,
    this.shownWhen,
  });

  final Words label;
  final IconData? icon;
  final bool advanced;
  final bool Function(PropertyContext part)? shownWhen;
  final void Function(PropertyContext part) run;
}

/// Looks share the groups of the document's page and add When.
final class LookSpec {
  const LookSpec({
    required this.page,
    this.id = 'looks',
    this.label = const Words('Looks'),
    this.list = const JsonPath('variants'),
    this.values = const JsonPath('presentation'),
    this.defaults = const JsonPath('presentation'),
    this.below = const <PartGroup>[],
    this.follows = const <String>{},
    this.copied = const <JsonPath>[],
    this.sampleName = const Words('variant'),
    this.sampleCondition = 'viewer.healthPercent <= 25',
    this.condition = 'when',
    this.same = const Words('Same as Default'),
  });

  /// The id of its group in Contents, for kinds with looks in several places.
  final String id;
  final Words label;
  final JsonPath list;

  /// Where the values stand inside a look. Empty when they stand beside its
  /// id.
  final JsonPath values;

  /// Where the values of Default stand in the document.
  final JsonPath defaults;

  /// The groups that both Default and a look have. Their paths are read from
  /// [defaults] and from [values].
  final PageSpec page;

  /// Lists that every look has of its own, such as the cells of a tab list.
  final List<PartGroup> below;

  /// Ids of the groups that follow Default until they are switched off. A new
  /// look starts without them and with a copy of the others.
  final Set<String> follows;

  /// What else a new look copies from Default, seen from [values].
  final List<JsonPath> copied;

  /// The name a new look starts with; a number follows when it is taken.
  final Words sampleName;
  final String sampleCondition;

  /// The key of the condition of a look.
  final String condition;

  /// The name of the switch that lets a group follow Default.
  final Words same;

  /// The key of the row Default.
  static const String defaultKey = '';

  PartGroup get group => lookGroup(this);
}

/// The settings of a part.
final class PageSpec {
  const PageSpec(this.groups, {this.known = const <JsonPath>[]});

  final List<GroupSpec> groups;

  /// Places that are shown somewhere else, so that Other keys leaves them
  /// out.
  final List<JsonPath> known;

  PageSpec and(List<GroupSpec> more) =>
      PageSpec(<GroupSpec>[...groups, ...more], known: known);
}

final class GroupSpec {
  const GroupSpec({
    required this.id,
    required this.label,
    required this.rows,
    this.open = false,
    this.advanced = false,
    this.actions = const <GroupAction>[],
    this.shownWhen,
    this.count,
    this.base = JsonPath.document,
    this.model,
    this.follows,
    this.same = const Words('Same as Default'),
  });

  /// [group] for values that stand at [base] in the part. The JSON model
  /// describes them at [model]. While none of them is written they are the
  /// ones at [follows], a place in the document, when that is given.
  GroupSpec.at(
    GroupSpec group,
    this.base, {
    this.model,
    this.follows,
    this.same = const Words('Same as Default'),
  }) : id = group.id,
       label = group.label,
       rows = group.rows,
       open = group.open,
       advanced = group.advanced,
       actions = group.actions,
       shownWhen = group.shownWhen,
       count = group.count;

  final String id;
  final Words label;
  final List<RowSpec> rows;
  final JsonPath base;
  final JsonPath? model;
  final JsonPath? follows;

  /// The name of the switch that keeps the group at [follows].
  final Words same;

  /// Whether it is unfolded before the person decides.
  final bool open;
  final bool advanced;
  final List<GroupAction> actions;
  final bool Function(PropertyContext context)? shownWhen;

  /// The list whose length stands beside the title.
  final JsonPath? count;
}

/// A button beside the title of a group.
final class GroupAction {
  const GroupAction(this.label, this.icon, this.run, {this.offWhen});

  final Words label;
  final IconData icon;
  final void Function(PropertyContext context) run;

  /// Why it cannot run now, or null when it can.
  final String? Function(PropertyContext context)? offWhen;
}

/// One setting. What it draws is in `property/rows/` for the plain ones and in
/// `value/` for the others.
abstract class RowSpec {
  const RowSpec(
    this.path,
    this.label, {
    this.help,
    this.advanced = false,
    this.shownWhen,
    this.onWrite,
    this.within,
    this.needed = false,
  });

  /// Seen from the root of the open part.
  final JsonPath path;

  /// Null takes the title of the JSON model.
  final Words? label;

  /// Key of `field_docs`. Null takes the key of the JSON model at [path].
  final String? help;
  final bool advanced;
  final bool Function(PropertyContext context)? shownWhen;

  /// For values whose change means more than one key. Null when done, else why
  /// not.
  final String? Function(PropertyContext context, Object? value)? onWrite;

  /// What the setting belongs to. Its control says it after [label], where the
  /// page has another row of the same name: "Enabled (List names)".
  final Words? within;

  /// Whether nothing works without the value, such as an id. It has no Reset,
  /// and its field cannot be emptied.
  final bool needed;

  /// The id of the field that holds the name of the whole part, such as its
  /// id. Null for every other setting.
  String? nameField(PropertyContext part) => null;

  /// Every place this row shows. A problem at one of them stands under it.
  List<JsonPath> get paths => <JsonPath>[path];

  /// What Reset writes where the JSON model has no default, for values that
  /// the server cannot do without.
  Object? get standard => null;

  /// What a look that stops following Default starts with where Default says
  /// nothing.
  Object? fresh(PropertyContext context) => context.defaultAt(path);

  /// What the row is drawn from. It is drawn again when this changed.
  Object? watch(PropertyContext context) => context.value(path);

  /// The rows that this one draws inside, each with the place it is seen from,
  /// so that a search finds them as well.
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      const <(PropertyContext, RowSpec)>[];

  Widget build(PropertyContext context);
}

/// A page of the dock that a kind brings.
final class DockPage {
  const DockPage(this.id, this.label, this.build, {this.icon, this.tools});

  final String id;
  final Words label;
  final IconData? icon;
  final Widget Function(PropertyContext context) build;

  /// What stands at the end of the header of the dock while the page shows.
  final Widget Function(PropertyContext context)? tools;
}

/// A value of the sample that only one kind needs.
sealed class SampleRow {
  const SampleRow(this.id, this.label, {this.advanced = false, this.within});

  final String id;
  final Words label;
  final bool advanced;

  /// Shows only while this one is on.
  final SampleSwitch? within;

  /// The value at first and after Reset sample.
  Object? get fallback;
}

final class SampleText extends SampleRow {
  const SampleText(
    super.id,
    super.label,
    this.fallback, {
    super.advanced,
    super.within,
    this.placeholder,
    this.check,
  });

  @override
  final String fallback;

  /// What counts while the field is empty.
  final Words? placeholder;

  /// Why a text cannot be taken, or null when it can.
  final String? Function(String text)? check;
}

/// Something that follows from the sample and that nobody sets.
final class SampleFact extends SampleRow {
  const SampleFact(
    super.id,
    super.label,
    this.read, {
    super.advanced,
    super.within,
  });

  final String Function(EditorSession session) read;

  @override
  Object? get fallback => null;
}

final class SampleNumber extends SampleRow {
  const SampleNumber(
    super.id,
    super.label,
    this.fallback, {
    super.advanced,
    super.within,
    this.min = 0,
    this.max = 1000000,
    this.decimals = 0,
    this.unit,
  });

  @override
  final double fallback;
  final double min, max;
  final int decimals;
  final Words? unit;
}

final class SampleSwitch extends SampleRow {
  const SampleSwitch(
    super.id,
    super.label, {
    super.advanced,
    super.within,
    this.fallback = false,
  });

  @override
  final bool fallback;
}

final class SampleChoice extends SampleRow {
  const SampleChoice(
    super.id,
    super.label,
    this.fallback,
    this.options, {
    super.advanced,
    super.within,
  });

  @override
  final String fallback;
  final List<(String, Words)> options;
}
