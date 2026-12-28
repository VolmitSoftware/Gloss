import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../commands/arrange.dart' show componentTypeLabel;
import '../../config/defaults.dart';
import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../property/add_button.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../value/entry_list.dart';
import '../../value/inner_rows.dart';
import '../../value/value_rows.dart';
import 'easing_curve.dart';
import 'menu_page.dart' show blockSteps;
import 'menu_rows.dart';

const JsonPath _type = JsonPath('data.type');

String componentType(PropertyContext part) => part.text(_type);

/// The settings of a component. Which ones it has depends on its type.
PageSpec componentPage(PropertyContext part) =>
    _pages[componentType(part)] ?? _unknown;

/// The type is a fact on the page and no setting.
const List<JsonPath> _shown = <JsonPath>[_type];

final Map<String, PageSpec> _pages = <String, PageSpec>{
  'button': PageSpec(<GroupSpec>[
    _component,
    _placement(hitbox: true),
    const GroupSpec(
      id: 'icon',
      label: Words('Icon'),
      open: true,
      rows: <RowSpec>[IconRows(JsonPath('data.icon'), Words('Icon'))],
    ),
    const GroupSpec(
      id: 'actions',
      label: Words('Actions'),
      open: true,
      count: JsonPath('data.actions'),
      rows: <RowSpec>[ActionRows(JsonPath('data.actions'), Words('Actions'))],
    ),
    _highlight,
    _tooltip,
    _motion,
  ], known: _shown),
  'decoration': PageSpec(<GroupSpec>[
    _component,
    _placement(hitbox: false),
    const GroupSpec(
      id: 'icon',
      label: Words('Icon'),
      open: true,
      rows: <RowSpec>[IconRows(JsonPath('data.icon'), Words('Icon'))],
    ),
    _motion,
  ], known: _shown),
  'toggle': PageSpec(<GroupSpec>[
    _component,
    _placement(hitbox: true),
    const GroupSpec(
      id: 'condition',
      label: Words('Condition'),
      open: true,
      rows: <RowSpec>[
        PlaceholderRow(JsonPath('data.condition'), Words('Placeholder')),
        TextRow(
          JsonPath('data.expectedValue'),
          Words('Expected value'),
          code: true,
          placeholder: Words('true'),
        ),
      ],
    ),
    _toggleIcon(on: true),
    _toggleIcon(on: false),
    const GroupSpec(
      id: 'trueActions',
      label: Words('Actions when it turns on'),
      count: JsonPath('data.trueActions'),
      rows: <RowSpec>[
        ActionRows(JsonPath('data.trueActions'), Words('True actions')),
      ],
    ),
    const GroupSpec(
      id: 'falseActions',
      label: Words('Actions when it turns off'),
      count: JsonPath('data.falseActions'),
      rows: <RowSpec>[
        ActionRows(JsonPath('data.falseActions'), Words('False actions')),
      ],
    ),
    _highlight,
    _motion,
  ], known: _shown),
  'slider': _values(const <RowSpec>[
    _label,
    NumberRow(JsonPath('data.min'), Words('Minimum'), fallback: 0),
    NumberRow(JsonPath('data.max'), Words('Maximum'), fallback: 100),
    NumberRow(JsonPath('data.step'), Words('Step'), fallback: 1),
    NumberRow(JsonPath('data.width'), Words('Width'), fallback: 2),
  ]),
  'field': _values(const <RowSpec>[
    _label,
    TextRow(JsonPath('data.initial'), Words('Initial value')),
    ChoiceRow(
      JsonPath('data.prompt'),
      Words('Prompt'),
      options: <Choice>[
        ('sign', Words('Sign')),
        ('anvil', Words('Anvil')),
        ('chat', Words('Chat')),
      ],
    ),
  ]),
  'tabs': _values(const <RowSpec>[
    NumberRow(JsonPath('data.spacing'), Words('Spacing'), fallback: 1),
  ], pages: true),
  'list': _values(const <RowSpec>[
    ExpressionRow(
      JsonPath('data.source'),
      Words('Source expression'),
      result: ExpressionKind.text,
    ),
    NumberRow(
      JsonPath('data.pageSize'),
      Words('Page size'),
      rule: NumberRule(min: 1, whole: true),
      fallback: 6,
    ),
    NumberRow(
      JsonPath('data.flow.columns'),
      Words('Columns'),
      rule: NumberRule(min: 1, whole: true),
      fallback: 3,
    ),
    NumberRow(
      JsonPath('data.flow.spacingX'),
      Words('Column spacing'),
      rule: blockSteps,
      unit: Words('blocks'),
      fallback: 1,
    ),
    NumberRow(
      JsonPath('data.flow.spacingY'),
      Words('Row spacing'),
      rule: blockSteps,
      unit: Words('blocks'),
      fallback: .5,
    ),
  ]),
};

const RowSpec _label = TextAreaRow(
  JsonPath('data.label'),
  Words('Label'),
  preview: true,
);

/// A type that this editor does not know. Its data stands in Other keys.
final PageSpec _unknown = PageSpec(<GroupSpec>[
  _component,
  _placement(hitbox: false),
  _motion,
], known: _shown);

PageSpec _values(List<RowSpec> rows, {bool pages = false}) =>
    PageSpec(<GroupSpec>[
      _component,
      _placement(hitbox: false),
      GroupSpec(
        id: 'values',
        label: const Words('Values'),
        open: true,
        rows: <RowSpec>[
          const TextRow(
            JsonPath('data.var'),
            Words('Session variable'),
            code: true,
          ),
          ...rows,
        ],
      ),
      if (pages)
        const GroupSpec(
          id: 'pages',
          label: Words('Pages'),
          open: true,
          count: JsonPath('data.tabs'),
          rows: <RowSpec>[_TabPages()],
        ),
      _motion,
    ], known: _shown);

const GroupSpec _component = GroupSpec(
  id: 'component',
  label: Words('Component'),
  open: true,
  rows: <RowSpec>[
    ComponentIdRow(),
    FactRow(Words('Type'), _typeName, code: false, copies: false),
    ConditionRow(JsonPath('show'), Words('Show condition'), advanced: true),
  ],
);

String _typeName(PropertyContext part) =>
    componentTypeLabel(componentType(part));

GroupSpec _placement({required bool hitbox}) => GroupSpec(
  id: 'placement',
  label: const Words('Placement'),
  open: true,
  rows: <RowSpec>[
    const VectorRow(
      JsonPath('offset'),
      Words('Offset'),
      rule: blockSteps,
      standard: <num>[0, 0, 0],
    ),
    if (hitbox)
      const GroupRow(JsonPath('data.hitbox'), Words('Hitbox'), <RowSpec>[
        HitboxLinkRow(),
        VectorRow(
          JsonPath('data.hitbox.offset'),
          Words('Offset'),
          rule: blockSteps,
          onWrite: _writeOffset,
        ),
        HitboxSizeRow(),
        NumberRow(
          JsonPath('data.hitbox.width'),
          Words('Width'),
          rule: NumberRule(min: .01, step: .05),
          unit: Words('blocks'),
          standard: huiDefaultHitboxWidth,
          shownWhen: hasHitboxSize,
        ),
        NumberRow(
          JsonPath('data.hitbox.height'),
          Words('Height'),
          rule: NumberRule(min: .01, step: .05),
          unit: Words('blocks'),
          standard: huiDefaultHitboxHeight,
          shownWhen: hasHitboxSize,
        ),
      ]),
  ],
);

String? _writeOffset(PropertyContext part, Object? value) =>
    writeHitbox(part, <String, Object?>{
      // The middle of what it is measured from is the default.
      'offset': value is List<Object?> && value.any((Object? each) => each != 0)
          ? value
          : null,
    });

const GroupSpec _highlight = GroupSpec(
  id: 'highlight',
  label: Words('Highlight'),
  rows: <RowSpec>[
    SliderRow(
      JsonPath('data.highlightModifier'),
      Words('Highlight modifier'),
      min: 0,
      max: 1,
      rule: NumberRule(step: .01),
    ),
    TimeRow(
      JsonPath('data.hoverDurationTicks'),
      Words('Duration'),
      rule: NumberRule(min: 0, max: 40, whole: true),
    ),
    ChoiceRow(
      JsonPath('data.hoverEasing'),
      Words('Easing'),
      menu: true,
      beside: EasingCurve.of,
      options: <Choice>[
        ('linear', Words('Linear')),
        ('ease_out_cubic', Words('Ease out cubic')),
        ('ease_in_out_cubic', Words('Ease in/out cubic')),
        ('back_out', Words('Back out')),
      ],
    ),
  ],
);

const GroupSpec _tooltip = GroupSpec(
  id: 'tooltip',
  label: Words('Tooltip'),
  advanced: true,
  count: JsonPath('data.tooltip.lines'),
  rows: <RowSpec>[
    LinesRow(JsonPath('data.tooltip.lines'), Words('Lines')),
    TimeRow(JsonPath('data.tooltip.delayTicks'), Words('Delay')),
    DisplayRows(JsonPath('data.tooltip.style'), Words('Display style')),
    BoxRows(JsonPath('data.tooltip.box'), Words('Box decoration')),
  ],
);

const GroupSpec _motion = GroupSpec(
  id: 'motion',
  label: Words('Motion'),
  rows: <RowSpec>[
    ExpressionRow(
      JsonPath('motion.x'),
      Words('X'),
      result: ExpressionKind.number,
    ),
    ExpressionRow(
      JsonPath('motion.y'),
      Words('Y'),
      result: ExpressionKind.number,
    ),
    ExpressionRow(
      JsonPath('motion.z'),
      Words('Z'),
      result: ExpressionKind.number,
    ),
    ExpressionRow(
      JsonPath('motion.scale'),
      Words('Scale'),
      result: ExpressionKind.number,
    ),
    ExpressionRow(
      JsonPath('motion.ticks'),
      Words('Easing ticks'),
      result: ExpressionKind.number,
      advanced: true,
    ),
  ],
);

// --- toggles ------------------------------------------------------------------------------

GroupSpec _toggleIcon({required bool on}) => GroupSpec(
  id: on ? 'trueIcon' : 'falseIcon',
  label: on ? const Words('True icon') : const Words('False icon'),
  open: true,
  actions: <GroupAction>[
    GroupAction(
      const Words('Copy from the other icon'),
      ArcaneIcon.copy,
      (PropertyContext part) => _copyIcon(part, to: on),
    ),
  ],
  rows: <RowSpec>[
    IconRows(
      JsonPath(on ? 'data.trueIcon' : 'data.falseIcon'),
      const Words('Icon'),
    ),
  ],
);

void _copyIcon(PropertyContext part, {required bool to}) {
  final String fromName = '${!to}', toName = '$to';
  final EditorStore store = part.workspace.store;
  store.editComponent(
    part.text(const JsonPath('id')),
    'copy $fromName icon to $toName',
    (HuiComponent edited) {
      if (edited.data case final HuiToggleData toggle) {
        if (to) {
          toggle.trueIcon = toggle.falseIcon?.copy();
        } else {
          toggle.falseIcon = toggle.trueIcon?.copy();
        }
      }
    },
  );
  part.session.messages.done(
    huiText(
      'Copied the {fromName} icon onto the {toName} icon',
      <String, Object?>{'fromName': fromName, 'toName': toName},
    ),
  );
}

// --- the pages of tabs ----------------------------------------------------------------------

final class _TabPages extends RowSpec {
  const _TabPages() : super(const JsonPath('data.tabs'), const Words('Pages'));

  static const List<RowSpec> _rows = <RowSpec>[
    TextRow.id(),
    TextRow(JsonPath('label'), Words('Label'), preview: true),
  ];

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: huiText('Pages'),
      entry: 'page',
      empty: huiText('No pages'),
      look: (PropertyContext page, int index) => EntryLook(
        page.text(const JsonPath('id')),
        summary: page.text(const JsonPath('label')),
      ),
      body: (PropertyContext page, int index, EntryTools tools) =>
          InnerRows(page, _rows, depth: 1),
      unique: (Object? copy, List<Object?> all) => <String, Object?>{
        ...copy! as Map<String, Object?>,
        'id': _freeId(all),
      },
      add: (void Function(Object? value) add) => AddButton(
        addText(huiText('Page')),
        () => add(<String, Object?>{
          'id': _freeId(
            context.value(path) as List<Object?>? ?? const <Object?>[],
          ),
          'label': huiText('New tab'),
        }),
      ),
    ),
  );

  static String _freeId(List<Object?> pages) {
    final Set<Object?> taken = <Object?>{
      for (final Object? page in pages)
        if (page case {'id': final Object? id}) id,
    };
    int number = pages.length + 1;
    while (taken.contains('tab-$number')) {
      number++;
    }
    return 'tab-$number';
  }
}
