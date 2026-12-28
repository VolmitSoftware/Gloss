import 'package:arcane_ui/arcane_ui.dart'
    show BuildContext, State, StatefulWidget, Widget;
import 'package:arcane_ui/workbench.dart';

import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'catalog.dart';
import 'inner_rows.dart';
import 'kept_values.dart';
import 'number_line.dart';
import 'pick_row.dart';

enum AnchorKind {
  position(Words('Position')),
  entity(Words('Entity')),
  player(Words('Player'));

  const AnchorKind(this.label);

  final Words label;

  /// The one that the file names. Null when it names none.
  static AnchorKind? of(Object? anchor) => switch (anchor) {
    {'entity': Object _} => entity,
    {'player': Object _} => player,
    {'world': Object _} || {'x': Object _} => position,
    _ => null,
  };

  Map<String, Object?> get _fresh => switch (this) {
    position => <String, Object?>{'world': 'world', 'x': 0, 'y': 64, 'z': 0},
    entity => <String, Object?>{'entity': ''},
    player => <String, Object?>{'player': ''},
  };

  static const Map<AnchorKind, List<RowSpec>> _rows =
      <AnchorKind, List<RowSpec>>{
        position: <RowSpec>[
          PickRow(
            JsonPath('world'),
            Words('World'),
            catalog: Catalog.worlds,
            free: true,
            placeholder: 'world',
          ),
          PlaceRow(),
        ],
        entity: <RowSpec>[
          TextRow(JsonPath('entity'), Words('Entity UUID'), code: true),
        ],
        player: <RowSpec>[
          PickRow(
            JsonPath('player'),
            Words('Player name'),
            catalog: Catalog.players,
            free: true,
          ),
        ],
      };
}

/// Where something stands: at a position, at an entity or at a player.
final class AnchorRows extends RowSpec {
  const AnchorRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.kinds = const <AnchorKind>{...AnchorKind.values},
  });

  final Set<AnchorKind> kinds;

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row
            in AnchorKind._rows[AnchorKind.of(context.value(path)) ??
                AnchorKind.position]!)
          (context.below(path), row),
      ];

  @override
  Widget build(PropertyContext context) =>
      WholeRow(context, this, _Anchor(context.below(path), this));
}

class _Anchor extends StatefulWidget {
  const _Anchor(this.part, this.owner);

  final PropertyContext part;
  final AnchorRows owner;

  @override
  State<_Anchor> createState() => _AnchorState();
}

class _AnchorState extends State<_Anchor> {
  static const String _chosenKey = 'chosen';

  PropertyContext get _part => widget.part;

  /// A file leaves an empty name out, so the kind that was chosen is kept here
  /// until it has one.
  AnchorKind get _kind =>
      AnchorKind.of(_part.value(JsonPath.document)) ??
      switch (KeptValues.of(_part, _chosenKey)) {
        final String name => AnchorKind.values.byName(name),
        _ => AnchorKind.position,
      };

  String? _choose(AnchorKind next) {
    final AnchorKind now = _kind;
    if (next == now) return null;
    final Object? value = _part.value(JsonPath.document);
    final String? problem = _part.document.write(
      _part.root,
      KeptValues.of(_part, next.name) ?? next._fresh,
      step: 'change anchor',
    );
    if (problem != null) return problem;
    KeptValues.keep(_part, now.name, value);
    KeptValues.keep(_part, _chosenKey, next.name);
    if (mounted) setState(() {});
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AnchorKind kind = _kind;
    final Set<AnchorKind> kinds = widget.owner.kinds;
    final List<RowSpec> rows = <RowSpec>[
      if (kinds.length > 1) _AnchorTypeRow(kinds, kind, _choose),
      ...AnchorKind._rows[kind]!,
    ];
    return InnerRows(_part, <RowSpec>[
      ...rows,
      ...otherKeys(_part, <String>{
        for (final RowSpec row in rows)
          for (final JsonPath path in row.paths) path.text,
      }),
    ], owner: widget.owner);
  }
}

/// What the anchor holds on to. Each kind keeps its values.
final class _AnchorTypeRow extends RowSpec {
  const _AnchorTypeRow(this.kinds, this.kind, this.choose)
    : super(JsonPath.document, const Words('Type'));

  final Set<AnchorKind> kinds;
  final AnchorKind kind;
  final String? Function(AnchorKind kind) choose;

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => WorkChoice<AnchorKind>(
      id: edit.id,
      label: edit.label,
      value: kind,
      disabled: edit.locked,
      options: <WorkOption<AnchorKind>>[
        for (final AnchorKind one in AnchorKind.values)
          if (kinds.contains(one)) WorkOption<AnchorKind>(one, one.label.text),
      ],
      onChanged: (AnchorKind next) => edit.refuse(choose(next)),
    ),
  );
}
