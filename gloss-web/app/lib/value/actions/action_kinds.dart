import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData;

import '../../config/gloss_menu_json_schema.dart';
import '../../logic/action_list.dart';
import '../../logic/duration_value.dart';
import '../../logic/json_schema.dart';
import '../../logic/number_value.dart';
import '../../model/model.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/model_rows.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../action_rows.dart';
import '../catalog.dart';
import '../condition_row.dart';
import '../dialog_rows.dart';
import '../expression_row.dart';
import '../pick_row.dart';
import '../number_line.dart';
import 'action_parts.dart';

/// What an action is called and which settings it has.
final class ActionKind {
  const ActionKind(
    this.type,
    this.label, {
    this.icon,
    this.rows,
    this.flow = false,
  });

  /// Its name in the file.
  final String type;
  final Words label;
  final IconData? icon;

  /// Its own settings. Null for the ones that this editor only passes on.
  final List<RowSpec> Function()? rows;

  /// Whether it says how others run instead of doing something itself.
  final bool flow;

  static ActionKind? of(Object? type) => _byType[type];

  /// The ones that a list offers.
  static final List<ActionKind> plain = <ActionKind>[
    for (final ActionKind kind in _kinds)
      if (kind.rows != null && !kind.flow) kind,
  ];
  static final List<ActionKind> flows = <ActionKind>[
    for (final ActionKind kind in _kinds)
      if (kind.flow) kind,
  ];

  static final Map<ActionKind, List<RowSpec>> _built =
      Map<ActionKind, List<RowSpec>>.identity();

  /// The settings of [action]. A type that this editor only passes on has the
  /// plain ones of the JSON model, and those that no model knows show as they
  /// stand in the file.
  static List<RowSpec> rowsOf(Map<String, Object?> action) {
    final ActionKind? kind = of(action['type']);
    if (kind?.rows case final List<RowSpec> Function() rows) {
      return _built[kind!] ??= rows();
    }
    return <RowSpec>[
      for (final GlossJsonField field
          in glossActionNode.variants[action['type']] ??
              const <GlossJsonField>[])
        if (!shared.contains(field.key))
          modelRow(field, JsonPath.document.key(field.key)),
    ];
  }

  /// Keys that every action may have.
  static const Set<String> shared = <String>{
    'trigger',
    'when',
    'cooldownTicks',
    'atTicks',
  };

  /// What a closed row shows after the name.
  static String summaryOf(Map<String, Object?> action) {
    String text(String key) => switch (action[key]) {
      final num number => formatNumber(number.toDouble()),
      final String text => text,
      _ => '',
    };
    return switch (action['type']) {
      'if' => text('when'),
      'switch' => text('on'),
      'emit' => text('name'),
      'chance' => '${text('percent')} %',
      'repeat' => '${text('times')} x',
      'delay' || 'cooldown' => switch (action['ticks']) {
        final num ticks => huiFormatDuration(
          ticks.toDouble(),
          HuiDurationUnit.ticks,
        ),
        _ => '',
      },
      'setState' => '${text('key')} = ${text('value')}',
      'addState' => '${text('key')} + ${text('value')}',
      'clearState' => text('key'),
      'command' ||
      'sound' ||
      'message' ||
      'teleport' ||
      'connect' ||
      'navigate' ||
      'dialog' ||
      'call' => _summary(action),
      _ => '',
    };
  }

  static String _summary(Map<String, Object?> action) {
    try {
      final HuiAction read = HuiAction.fromJson(action);
      if (read is HuiNavigateAction && !read.requiresTarget) {
        return navigationModes
                .where((Choice mode) => mode.$1 == read.mode)
                .firstOrNull
                ?.$2
                .text ??
            read.mode;
      }
      return actionSummary(read);
    } on HuiFormatException {
      return '';
    }
  }
}

final Map<String, ActionKind> _byType = <String, ActionKind>{
  for (final ActionKind kind in _kinds) kind.type: kind,
};

const TextRow _stateKey = TextRow(
  JsonPath('key'),
  Words('State key'),
  code: true,
);
const ChoiceRow _stateTarget = ChoiceRow(
  JsonPath('target'),
  Words('Target'),
  options: <Choice>[
    ('viewer', Words('Viewer')),
    ('subject', Words('Subject')),
    ('source', Words('Source')),
  ],
  none: Words('Default'),
);
const ExpressionRow _stateValue = ExpressionRow(
  JsonPath('value'),
  Words('Value'),
  result: ExpressionKind.text,
);
const RowSpec _then = ActionRows.inside(JsonPath('then'), Words('Then'));
const RowSpec _else = ActionRows.inside(JsonPath('else'), Words('Otherwise'));
const RowSpec _steps = ActionRows.inside(JsonPath('steps'), Words('Steps'));

const List<ActionKind> _kinds = <ActionKind>[
  ActionKind(
    'command',
    Words('Command'),
    icon: ArcaneIcon.terminal,
    rows: _command,
  ),
  ActionKind('sound', Words('Sound'), icon: ArcaneIcon.volume2, rows: _sound),
  ActionKind(
    'navigate',
    Words('Navigate'),
    icon: ArcaneIcon.externalLink,
    rows: _navigate,
  ),
  ActionKind(
    'message',
    Words('Message'),
    icon: ArcaneIcon.messageCircle,
    rows: _message,
  ),
  ActionKind(
    'teleport',
    Words('Teleport'),
    icon: ArcaneIcon.locateFixed,
    rows: _teleport,
  ),
  ActionKind(
    'connect',
    Words('Connect'),
    icon: ArcaneIcon.share2,
    rows: _connect,
  ),
  ActionKind(
    'dialog',
    Words('Dialog'),
    icon: ArcaneIcon.appWindow,
    rows: dialogRows,
  ),
  ActionKind('call', Words('Named action'), icon: ArcaneIcon.zap, rows: _call),
  ActionKind('sequence', Words('Sequence'), flow: true, rows: _sequence),
  ActionKind(
    'parallel',
    Words('At the same time'),
    flow: true,
    rows: _parallel,
  ),
  ActionKind('repeat', Words('Repeat'), flow: true, rows: _repeat),
  ActionKind('if', Words('If'), flow: true, rows: _if),
  ActionKind('switch', Words('Switch'), flow: true, rows: _switch),
  ActionKind('chance', Words('Chance'), flow: true, rows: _chance),
  ActionKind('delay', Words('Delay'), flow: true, rows: _delay),
  ActionKind('cooldown', Words('Cooldown'), flow: true, rows: _cooldown),
  ActionKind('setState', Words('Set state'), flow: true, rows: _setState),
  ActionKind('addState', Words('Add to state'), flow: true, rows: _setState),
  ActionKind('clearState', Words('Clear state'), flow: true, rows: _clearState),
  ActionKind('emit', Words('Send event'), flow: true, rows: _emit),
  ActionKind('stop', Words('Stop'), flow: true, rows: _none),
  ActionKind('title', Words('Title')),
  ActionKind('actionbar', Words('Action bar')),
  ActionKind('bossbar', Words('Boss bar')),
  ActionKind('surface', Words('Surface')),
  ActionKind('close', Words('Close')),
  ActionKind('inventory', Words('Inventory')),
  ActionKind('particle', Words('Particle')),
  ActionKind('camera', Words('Camera')),
  ActionKind('glow', Words('Glow')),
];

List<RowSpec> _none() => const <RowSpec>[];

List<RowSpec> _command() => const <RowSpec>[
  TextRow(
    JsonPath('command'),
    Words('Command'),
    placeholder: Words('warp shop'),
    code: true,
  ),
  ChoiceRow(
    JsonPath('source'),
    Words('Run as'),
    options: <Choice>[
      ('player', Words('Player')),
      ('server', Words('Server console')),
    ],
  ),
];

List<RowSpec> _sound() => const <RowSpec>[
  PickRow(
    JsonPath('sound'),
    Words('Sound'),
    catalog: Catalog.sounds,
    free: true,
  ),
  SoundCategoryRow(),
  SliderRow(
    JsonPath('volume'),
    Words('Volume'),
    min: 0,
    max: 2,
    step: .05,
    rule: NumberRule(min: 0, decimals: 2, step: .05),
  ),
  SliderRow(
    JsonPath('pitch'),
    Words('Pitch'),
    min: .5,
    max: 2,
    step: .05,
    rule: NumberRule(min: 0, decimals: 2, step: .05),
  ),
];

/// What a navigation does with the pages that are open.
const List<Choice> navigationModes = <Choice>[
  ('push', Words('Push')),
  ('replace', Words('Replace')),
  ('back', Words('Back')),
  ('home', Words('Home')),
  ('close', Words('Close')),
  ('page', Words('Page')),
];

List<RowSpec> _navigate() => <RowSpec>[
  const ChoiceRow(JsonPath('mode'), Words('Mode'), options: navigationModes),
  PickRow(
    const JsonPath('target'),
    const Words('Target menu'),
    catalog: Catalog.menus,
    free: true,
    placeholder: 'shops/confirm',
    shownWhen: (PropertyContext part) => <String>{
      'push',
      'replace',
    }.contains(part.text(const JsonPath('mode'), 'push')),
  ),
  TextRow(
    const JsonPath('target'),
    const Words('Page'),
    code: true,
    shownWhen: (PropertyContext part) =>
        part.text(const JsonPath('mode')) == 'page',
  ),
];

List<RowSpec> _message() => const <RowSpec>[
  TextAreaRow(JsonPath('message'), Words('Message'), preview: true),
];

List<RowSpec> _teleport() => const <RowSpec>[
  PickRow(
    JsonPath('world'),
    Words('World key'),
    catalog: Catalog.worlds,
    free: true,
  ),
  PlaceRow(),
  FacingRow(),
];

List<RowSpec> _connect() => const <RowSpec>[
  PickRow(
    JsonPath('server'),
    Words('Proxy server'),
    catalog: Catalog.servers,
    free: true,
  ),
];

List<RowSpec> _call() => const <RowSpec>[
  PickRow(
    JsonPath('action'),
    Words('Named action'),
    catalog: Catalog.actions,
    free: true,
  ),
];

List<RowSpec> _sequence() => const <RowSpec>[
  SwitchRow(JsonPath('skippable'), Words('Skippable')),
  TextRow(JsonPath('once'), Words('State key'), code: true),
  _steps,
  ActionRows.inside(JsonPath('onSkip'), Words('When skipped')),
];

List<RowSpec> _parallel() => const <RowSpec>[BranchesRow()];

List<RowSpec> _repeat() => const <RowSpec>[
  NumberRow(
    JsonPath('times'),
    Words('Count'),
    rule: NumberRule(min: 1, max: 100000, whole: true),
  ),
  TimeRow(
    JsonPath('everyTicks'),
    Words('Interval'),
    rule: NumberRule(min: 0, max: 1728000, whole: true, optional: true),
  ),
  ConditionRow(JsonPath('while'), Words('While')),
  _steps,
];

// The condition of "if" is the one that every action has.
List<RowSpec> _if() => const <RowSpec>[_then, _else];

List<RowSpec> _switch() => const <RowSpec>[
  ExpressionRow(
    JsonPath('on'),
    Words('Expression'),
    result: ExpressionKind.text,
  ),
  casesRow,
  ActionRows.inside(JsonPath('default'), Words('Otherwise')),
];

List<RowSpec> _chance() => const <RowSpec>[
  SliderRow(
    JsonPath('percent'),
    Words('Percent'),
    min: 0,
    max: 100,
    step: 1,
    rule: NumberRule(min: 0, max: 100),
  ),
  _then,
  _else,
];

List<RowSpec> _delay() => const <RowSpec>[
  TimeRow(
    JsonPath('ticks'),
    Words('Duration'),
    rule: NumberRule(min: 1, max: 1728000, whole: true),
  ),
];

List<RowSpec> _cooldown() => const <RowSpec>[
  TextRow(JsonPath('key'), Words('Name'), code: true),
  TimeRow(
    JsonPath('ticks'),
    Words('Duration'),
    rule: NumberRule(min: 1, max: 2147483647, whole: true),
  ),
  _then,
  _else,
];

List<RowSpec> _setState() => const <RowSpec>[
  _stateKey,
  _stateValue,
  _stateTarget,
];

List<RowSpec> _clearState() => const <RowSpec>[_stateKey, _stateTarget];

List<RowSpec> _emit() => const <RowSpec>[
  TextRow(JsonPath('name'), Words('Name'), code: true),
];
