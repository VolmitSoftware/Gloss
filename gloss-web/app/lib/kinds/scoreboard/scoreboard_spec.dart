import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'game_rows.dart';
import 'scoreboard_rows.dart';
import 'scoreboard_stage.dart';

final class ScoreboardSpec extends KindSpec {
  const ScoreboardSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.scoreboard;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    partsOnPage(_looks.group),
    const GroupSpec(
      id: 'selection',
      label: Words('Selection'),
      open: true,
      rows: <RowSpec>[
        NumberRow(
          JsonPath('select.priority'),
          Words('Priority'),
          rule: NumberRule(whole: true),
        ),
        ConditionRow(JsonPath('select.when'), Words('When')),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  LookSpec? get looks => _looks;
  static final LookSpec _looks = LookSpec(
    below: <PartGroup>[_sections, _pages],
    page: const PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'title',
        label: Words('Header'),
        open: true,
        rows: <RowSpec>[
          TextRow(
            JsonPath('title'),
            Words('Title'),
            preview: true,
            placeholder: Words('&d&lGloss'),
          ),
          SwitchRow(JsonPath('hideNumbers'), Words('Hide score numbers')),
        ],
      ),
      GroupSpec(
        id: 'lines',
        label: Words('Lines'),
        open: true,
        count: JsonPath('lines'),
        rows: <RowSpec>[
          LinesRow(
            JsonPath('lines'),
            Words('Lines'),
            textKey: 'text',
            lineRows: scoreboardLineRows,
            other: sectionLine,
          ),
        ],
      ),
      GroupSpec(
        id: 'rotation',
        label: Words('Rotation and refresh'),
        advanced: true,
        rows: <RowSpec>[
          ChoiceRow(
            JsonPath('layout.overflow'),
            Words('Overflow'),
            options: <Choice>[
              ('truncate', Words('Truncate')),
              ('error', Words('Reject overflow')),
            ],
          ),
          AutomaticTimeRow(
            JsonPath('layout.refresh.titleTicks'),
            Words('Title interval'),
          ),
          AutomaticTimeRow(
            JsonPath('layout.refresh.textTicks'),
            Words('Text interval'),
          ),
          AutomaticTimeRow(
            JsonPath('layout.refresh.valueTicks'),
            Words('Value interval'),
          ),
        ],
      ),
    ]),
  );

  static const JsonPath _sectionList = JsonPath('presentation.layout.sections');
  static final PartGroup _sections = PartGroup(
    id: 'sections',
    label: const Words('Sections'),
    list: _sectionList,
    ordered: false,
    advanced: true,
    line: (PropertyContext section) =>
        PartLine('${section.root.last}', icon: ArcaneIcon.rows3),
    page: (PropertyContext _) => const PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'section',
        label: Words('Section'),
        open: true,
        rows: <RowSpec>[
          NameRow.key(label: Words('Id'), check: _isId, rename: _renameSection),
        ],
      ),
      GroupSpec(
        id: 'lines',
        label: Words('Lines'),
        open: true,
        count: JsonPath.document,
        rows: <RowSpec>[
          LinesRow(
            JsonPath.document,
            Words('Lines'),
            textKey: 'text',
            lineRows: scoreboardLineRows,
            other: sectionLine,
          ),
        ],
      ),
    ]),
    add: <PartAdd>[
      addUpTo(
        64,
        const Words('Section'),
        _sectionList,
        stem: 'section',
        named: true,
        make: (PropertyContext _, String _) => <Object?>[],
      ),
    ],
  );

  static const JsonPath _pageList = JsonPath('presentation.layout.pages');
  static final PartGroup _pages = PartGroup(
    id: 'pages',
    label: const Words('Pages'),
    list: _pageList,
    advanced: true,
    line: (PropertyContext page) =>
        PartLine(partName(page), icon: ArcaneIcon.fileText),
    page: (PropertyContext _) => const PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'page',
        label: Words('Page'),
        open: true,
        rows: <RowSpec>[
          NameRow.id(),
          PageTitleRow(),
          TimeRow(
            JsonPath('durationTicks'),
            Words('Duration'),
            rule: NumberRule(min: 1, max: 72000, whole: true),
          ),
          ConditionRow(JsonPath('show'), Words('Show condition')),
        ],
      ),
      GroupSpec(
        id: 'lines',
        label: Words('Lines'),
        open: true,
        count: JsonPath('lines'),
        rows: <RowSpec>[
          LinesRow(
            JsonPath('lines'),
            Words('Lines'),
            textKey: 'text',
            lineRows: scoreboardLineRows,
            other: sectionLine,
          ),
        ],
      ),
    ]),
    add: <PartAdd>[
      addUpTo(
        64,
        const Words('Page'),
        _pageList,
        stem: 'page',
        make: (PropertyContext _, String id) => <String, Object?>{
          'id': id,
          'lines': <Object?>[],
          'durationTicks': 100,
        },
      ),
    ],
  );

  @override
  List<PartGroup> get parts => <PartGroup>[_objectives];

  static const Map<String, Words> _slots = <String, Words>{
    'playerList': Words('Player list'),
    'belowName': Words('Below name'),
  };
  static final PartGroup _objectives = PartGroup(
    id: 'objectives',
    label: const Words('Objectives'),
    list: const JsonPath('objectives'),
    advanced: true,
    ordered: false,
    fixed: true,
    entries: (PropertyContext _) => <PartEntry>[
      for (final String slot in _slots.keys)
        (key: slot, path: JsonPath('objectives.$slot')),
    ],
    line: (PropertyContext slot) => PartLine(
      _slots[slot.part.key]?.text ?? slot.part.key,
      icon: ArcaneIcon.hash,
      muted: !BlockRow.isThere(slot),
    ),
    page: (PropertyContext _) => const PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'objective',
        label: Words('Objective'),
        open: true,
        rows: <RowSpec>[
          BlockRow(Words('Enabled'), <String, Object?>{}),
          TextRow(
            JsonPath('title'),
            Words('Title'),
            preview: true,
            shownWhen: BlockRow.isThere,
          ),
          ExpressionRow(
            JsonPath('value'),
            Words('Numeric value'),
            result: ExpressionKind.number,
            shownWhen: BlockRow.isThere,
          ),
          ChoiceRow(
            JsonPath('renderType'),
            Words('Render type'),
            anyCase: true,
            options: <Choice>[
              ('integer', Words('Integer')),
              ('hearts', Words('Hearts')),
            ],
            shownWhen: BlockRow.isThere,
          ),
          ChoiceRow(
            JsonPath('format'),
            Words('Score format'),
            anyCase: true,
            options: scoreFormats,
            shownWhen: BlockRow.isThere,
          ),
          TextRow(
            JsonPath('valueText'),
            Words('Formatted value'),
            preview: true,
            shownWhen: BlockRow.isThere,
          ),
          ConditionRow(
            JsonPath('show'),
            Words('Viewer condition'),
            shownWhen: BlockRow.isThere,
          ),
          ConditionRow(
            JsonPath('subjects'),
            Words('Subject condition'),
            shownWhen: BlockRow.isThere,
          ),
          TimeRow(
            JsonPath('refreshTicks'),
            Words('Refresh interval'),
            rule: NumberRule(min: 1, max: 72000, whole: true),
            shownWhen: BlockRow.isThere,
          ),
          ChoiceRow(
            JsonPath('conflict'),
            Words('Slot conflict'),
            anyCase: true,
            options: <Choice>[
              ('yield', Words('Yield')),
              ('override', Words('Override')),
            ],
            shownWhen: BlockRow.isThere,
          ),
        ],
      ),
    ]),
  );

  @override
  Widget stage(PropertyContext context) => ScoreboardStage(context);
}

final RegExp _id = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$');

String? _isId(String name) => _id.hasMatch(name)
    ? null
    : huiText(
        'Use a section ID of 1–64 letters, digits, dots, underscores or hyphens, starting with a letter or digit.',
      );

/// Gives a section another name in its place, and every line of the look that
/// stands for it.
String? _renameSection(PropertyContext section, String from, String to) {
  final JsonPath look = section.root.parent!.parent!.parent!;
  Object? follow(Object? node) => switch (node) {
    final Map<String, Object?> map => <String, Object?>{
      for (final MapEntry<String, Object?> entry in map.entries)
        entry.key: entry.key == 'section' && entry.value == from
            ? to
            : follow(entry.value),
    },
    final List<Object?> list => <Object?>[
      for (final Object? entry in list) follow(entry),
    ],
    _ => node,
  };
  return section.document.change(
    (Map<String, Object?> document) => jsonChanged(document, look, (
      Object? presentation,
    ) {
      if (presentation is! Map<String, Object?>) return null;
      final Object? followed = jsonChanged(
        presentation,
        const JsonPath('layout.sections'),
        (Object? sections) => sections is! Map<String, Object?>
            ? null
            : <String, Object?>{
                for (final MapEntry<String, Object?> entry in sections.entries)
                  entry.key == from ? to : entry.key: entry.value,
              },
      );
      return follow(followed);
    }),
    step: 'rename section',
  );
}
