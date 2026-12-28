import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../property/json_path.dart';
import '../../property/looks.dart' show freeName;
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'hologram_stage.dart';
import 'own_looks.dart';

final class HologramSpec extends KindSpec {
  const HologramSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.hologram;

  static const JsonPath _lines = JsonPath('lines');
  static const JsonPath _pages = JsonPath('pages');

  /// What a line has beside its text or its icon.
  static const List<RowSpec> _lineRows = <RowSpec>[
    NumberRow(
      JsonPath('scale'),
      Words('Scale'),
      rule: NumberRule(min: .01, max: 64, step: .1, optional: true),
    ),
    ConditionRow(JsonPath('show'), Words('Show condition'), advanced: true),
  ];

  static const GroupSpec _text = GroupSpec(
    id: 'lines',
    label: Words('Lines'),
    open: true,
    count: _lines,
    rows: <RowSpec>[
      LinesRow(
        _lines,
        Words('Lines'),
        textKey: 'text',
        icons: true,
        lineRows: _lineRows,
      ),
    ],
  );

  static final GroupSpec _display = displayGroups[0];
  static final GroupSpec _box = displayGroups[1];
  static final GroupSpec _particles = displayGroups[2];

  static final LookSpec _looks = LookSpec(
    defaults: JsonPath.document,
    page: PageSpec(<GroupSpec>[_text, _display, _box, _particles]),
    follows: const <String>{'lines', 'display', 'box', 'particles'},
  );

  /// Gloss takes lines or pages, never both, so a hologram with pages has its
  /// lines there.
  static bool _hasLines(PropertyContext context) {
    final Object? json = context.value(JsonPath.document);
    return !hasEntries(json, _pages) || hasEntries(json, _lines);
  }

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    GroupSpec(
      id: _text.id,
      label: _text.label,
      open: true,
      count: _text.count,
      rows: _text.rows,
      shownWhen: _hasLines,
    ),
    const GroupSpec(
      id: 'position',
      label: Words('Placement'),
      open: true,
      rows: <RowSpec>[
        PickRow(
          JsonPath('anchor.world'),
          Words('World'),
          catalog: Catalog.worlds,
          free: true,
          placeholder: 'world',
        ),
        VectorRow(
          JsonPath('anchor.position'),
          Words('Position'),
          rule: NumberRule(step: .5, decimals: 2),
        ),
        NumberRow(
          JsonPath('viewDistance'),
          Words('View range'),
          rule: NumberRule(min: 4, max: 128),
          unit: Words('blocks'),
        ),
      ],
    ),
    _display,
    _box,
    const GroupSpec(
      id: 'turn',
      label: Words('Rotation'),
      rows: <RowSpec>[
        _TurnRow(JsonPath('yaw'), Words('Yaw'), 180, <String>{
          'fixed',
          'horizontal',
        }),
        _TurnRow(
          JsonPath('pitch'),
          Words.of('field.pitch.orientation', 'Pitch'),
          90,
          <String>{'fixed', 'vertical'},
        ),
      ],
    ),
    _particles,
    const GroupSpec(
      id: 'actions',
      label: Words('Actions'),
      advanced: true,
      count: JsonPath('actions'),
      rows: <RowSpec>[
        ActionRows(
          JsonPath('actions'),
          Words('Actions'),
          scope: ActionScope.hologram,
        ),
      ],
    ),
    const GroupSpec(
      id: 'hitbox',
      label: Words('Hitbox'),
      advanced: true,
      rows: <RowSpec>[
        NumberRow(
          JsonPath('hitbox.width'),
          Words('Width'),
          rule: _hitbox,
          unit: Words('blocks'),
        ),
        NumberRow(
          JsonPath('hitbox.height'),
          Words('Height'),
          rule: _hitbox,
          unit: Words('blocks'),
        ),
        SwitchRow(JsonPath('hitbox.perLine'), Words('One for every line')),
      ],
    ),
    const GroupSpec(
      id: 'refresh',
      label: Words('Display refresh'),
      advanced: true,
      rows: <RowSpec>[
        TimeRow(
          JsonPath('refreshTicks'),
          Words('Refresh ticks'),
          rule: NumberRule(min: 1, max: 200, whole: true),
        ),
        RefreshRows(JsonPath('refresh'), Words('Refresh interval')),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  static const NumberRule _hitbox = NumberRule(
    min: .01,
    max: 64,
    step: .1,
    optional: true,
  );

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    otherLooks(_looks),
    PartGroup(
      id: 'pages',
      label: const Words('Pages'),
      list: _pages,
      advanced: true,
      page: (PropertyContext _) => _pagePage,
      line: (PropertyContext part) => PartLine(
        partName(part),
        note: _condition(part),
        icon: ArcaneIcon.fileText,
      ),
      add: const <PartAdd>[
        PartAdd.by(Words('Page'), run: _addPage, icon: ArcaneIcon.fileText),
      ],
    ),
  ];

  static String? _condition(PropertyContext part) =>
      switch (part.value(const JsonPath('show'))) {
        final String show when show != 'true' => show,
        false => 'false',
        _ => null,
      };

  static const PageSpec _pagePage = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'page',
      label: Words('Page'),
      open: true,
      rows: <RowSpec>[
        NameRow.id(),
        ConditionRow(JsonPath('show'), Words('Show condition')),
      ],
    ),
    _text,
  ]);

  /// The first page takes the lines of the hologram, because Gloss refuses a
  /// file that has both.
  static String? _addPage(PropertyContext holder) {
    final Object? json = holder.value(JsonPath.document);
    final List<Object?> pages = switch (_pages.read(json)) {
      final List<Object?> pages => pages,
      _ => const <Object?>[],
    };
    final Object? lines = _lines.read(json);
    final String id = freeName('page', <String>{
      for (final Object? page in pages)
        if (page case {'id': final String id}) id,
    });
    final bool takes = pages.isEmpty && hasEntries(json, _lines);
    final String? problem = holder.document.change(
      (Map<String, Object?> document) => <String, Object?>{
        ...document,
        if (takes) 'lines': <Object?>[],
        'pages': <Object?>[
          ...pages,
          <String, Object?>{
            'id': id,
            'lines': takes ? lines : <Object?>['&f${const Words('Text').text}'],
          },
        ],
      },
      step: 'add page',
    );
    if (problem == null) return id;
    holder.session.messages.problem(problem);
    return null;
  }

  @override
  Widget stage(PropertyContext context) => HologramStage(context);
}

/// An angle, with a word about the ways to turn that leave it out.
final class _TurnRow extends RowSpec {
  const _TurnRow(super.path, super.label, this.limit, this.usedBy);

  final double limit;

  /// The turns of the display that read this angle.
  final Set<String> usedBy;

  static const JsonPath _billboard = JsonPath('style.billboard');

  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    context.value(_billboard),
  ];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => NumberField(
      id: edit.id,
      label: edit.label,
      value: switch (context.value(path)) {
        final num angle => angle.toDouble(),
        _ => null,
      },
      fallback: 0,
      rule: NumberRule(min: -limit, max: limit, step: 15),
      unit: '°',
      locked: edit.locked,
      onRefused: edit.refuse,
      onWrite: (double? value) => value == null
          ? edit.clear()
          : edit.write(NumberRule(step: 15, max: limit).stored(value)),
    ),
    note: usedBy.contains(context.text(_billboard, 'center'))
        ? null
        : const Words('Unused by this billboard mode').text,
  );
}
