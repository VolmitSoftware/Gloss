/// What a press or a trigger does, action by action, without a page.
library;

import 'package:block_stage/block_stage.dart' show Eye, Vector3;
import 'package:mcp_link/mcp_link.dart';

import '../kinds/menu/menu_play.dart' show MenuPlay;
import '../kinds/menu/menu_player.dart';
import '../kinds/menu/menu_run.dart';
import '../kinds/menu/menu_things.dart' show MenuPart;
import '../kinds/scoreboard/game_text.dart';
import '../logic/behavior_triggers.dart';
import '../logic/menu_component_expansion.dart' show menuExpressionSamples;
import '../logic/world/config_defaults.dart';
import '../model/model.dart';
import '../session/editor_session.dart';
import '../stage/hud/action_run.dart';
import '../stage/hud/stage_event.dart';
import '../stage/stage_situation.dart';
import '../stage/world_models.dart';
import '../state/document_reading.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import '../world/reading_context.dart';
import '../world/world_behaviors.dart';
import '../world/world_documents.dart';
import 'sample_values.dart';
import 'trial.dart';
import 'workspace_files.dart';

/// The keys whose value is a list of actions.
const Set<String> _lists = <String>{
  'actions',
  'trueActions',
  'falseActions',
  'do',
  'then',
  'else',
  'steps',
  'branches',
  'cases',
  'default',
  'unsupported',
  'onTimeout',
};

final class PlayTools {
  const PlayTools(this._files);

  final WorkspaceFiles _files;

  Future<Json> play(ToolCall call) async {
    final WorkspaceDoc document = await _files.documentAt(call.text('path')!);
    final Json file = _files.neededFile(document);
    await _files.listsRead();
    call.check();
    final String? at = call.text('at');
    if (at == null) {
      return <String, Object?>{
        'path': _files.pathOf(document),
        'places': _placesIn(file),
      };
    }
    final _Game game = _Game(_files, document, file, at, call);
    try {
      return game.play();
    } finally {
      game.close();
    }
  }

  /// Everything of [file] that can be pressed or started.
  static List<String> _placesIn(Json file) {
    final List<String> places = <String>[];
    void look(Object? node, List<Object> way) {
      switch (node) {
        case final Json map:
          if (_takesPress(way, map) || _hasTrigger(way, map)) {
            places.add(pointerOf(way));
            return;
          }
          for (final MapEntry<String, Object?> each in map.entries) {
            final List<Object> to = <Object>[...way, each.key];
            switch (each.value) {
              case final List<Object?> actions when _lists.contains(each.key):
                if (actions.isNotEmpty) places.add(pointerOf(to));
              case final Object? value:
                look(value, to);
            }
          }
        case final List<Object?> list:
          for (final (int index, Object? each) in list.indexed) {
            look(each, <Object>[...way, index]);
          }
      }
    }

    // The named ones are lists of their own, whatever they are called.
    final Object? named = file['actions'];
    look(<String, Object?>{
      ...file,
      if (named is Json) 'actions': null,
    }, const <Object>[]);
    return <String>[
      ...places,
      if (named is Json)
        for (final String name in named.keys)
          pointerOf(<String>['actions', name]),
    ];
  }

  static bool _hasTrigger(List<Object> way, Json entry) =>
      way.length == 2 && way.first == 'on' && entry.containsKey('do');

  static bool _takesPress(List<Object> way, Json component) =>
      way.length > 1 &&
      way[way.length - 2] == 'components' &&
      switch (component['data']) {
        {'type': 'button' || 'toggle' || 'slider' || 'tabs' || 'field'} => true,
        {'type': 'list', 'template': {'type': 'button' || 'toggle'}} => true,
        _ => false,
      };
}

/// Ends a run that says enough.
final class _Enough implements Exception {
  const _Enough();
}

/// One press or trigger, for a player of its own.
final class _Game {
  _Game(this._files, this._document, this._file, this._at, this._call)
    : _trial = Trial(_files.open) {
    _session = _trial.sessionOn(_files.session, _document);
  }

  final WorkspaceFiles _files;
  final WorkspaceDoc _document;
  final Json _file;
  final String _at;
  final ToolCall _call;
  final Trial _trial;
  late final EditorSession _session;

  EditorStore get _store => _trial.store;
  late final WorldDocuments _documents = WorldDocuments(_store);
  late final DocumentReading _reading = _documents.byId(_document.id)!;
  late final String _click = _call.text('click') ?? 'left_click';

  late final WorldBehaviors _behaviors = WorldBehaviors(
    session: _session,
    store: _store,
    documents: _heard,
    answer: (StageEvent _, double _) {},
    onWorld: _inWorld,
    ran: _started,
    did: (Json action, double tick) => _say(action, tick, _behaviors.state),
  );
  MenuRun? _menu;
  ActionRun? _list;

  static const int _most = 300, _minute = 1200;
  final List<Json> _steps = <Json>[];
  int _tick = 0;

  /// Why nothing happens, and which list of a toggle ran.
  String? _nothing, _runs;

  Json play() {
    if (_reading.unread != null) {
      throw Refusal(
        '${_files.pathOf(_document)} cannot be played before its text can be read. gloss_validate says what is wrong.',
      );
    }
    ConfigDefaults.everyone.forEach(_session.sample.begin);
    if (_call.arguments['sample'] case final Json values) {
      fillSample(_session.sample, values, _session.spec!);
    }
    final Object? here = readAt(_file, _at);
    final List<String> way = partsOf(_at);
    bool isCut = false;
    try {
      switch (_reading.model) {
        case HuiMenu()
            when way.length > 1 && way[way.length - 2] == 'components':
          _press(here, way);
        case final GlossBehaviorDoc behavior
            when way.length > 1 && way.first == 'on':
          _trigger(
            behavior,
            int.parse(way[1]),
            way.length == 2 ? null : _actions(here),
          );
        default:
          _run(_actions(here), way);
      }
      _follow();
    } on _Enough {
      isCut = true;
    }
    if (_steps.isEmpty && _menu?.isOpen != false) {
      _nothing ??= 'No action ran. Their clicks or conditions do not match.';
    }
    return <String, Object?>{
      'path': _files.pathOf(_document),
      'at': _at,
      'nothing': ?_nothing,
      if (_file['enabled'] == false) 'enabled': false,
      'runs': ?_runs,
      'steps': _steps,
      if (isCut) 'cut': true,
      if (!isCut && _waits) 'goesOn': true,
      if (_menu case final MenuRun menu when _nothing == null)
        if (menu.isOpen)
          'menu': _files.pathOf(
            _documents.named<HuiMenu>(menu.id)?.document ?? _document,
          )
        else
          'closed': true,
      'values': <String, Object?>{
        for (final MapEntry<String, Object> each in <String, Object>{
          ...?_menu?.values,
          ...?_list?.values,
          ..._behaviors.state,
        }.entries)
          each.key: _plain(each.value),
      },
    };
  }

  void close() {
    _session.dispose();
    _trial.dispose();
  }

  // --- what is played -----------------------------------------------------------

  void _press(Object? component, List<String> way) {
    final String id = component is Json ? '${component['id']}' : '';
    late final MenuRun run;
    run = _menu = MenuRun(
      menuOf: (String id) => _documents.of<HuiMenu>()[id],
      onPressed: _pressed,
      ran: (Json action, double tick) => _say(action, tick, run.values),
      onWorld: _behaviors.happens,
    );
    final Map<String, Object> given = _given(const <String>{
      'session',
      'state',
    });
    _declare(given);
    run.open(_reading.runtimeId, by: MenuPlayer.start);
    run.values
      ..addAll(_behaviors.state)
      ..addAll(given);
    final MenuShot shown = run.draw(
      StageSituation(
        ReadingContext(_session, _session.open!, _reading),
        ms: 0,
        tick: 0,
        eye: Eye(
          MenuPlayer.start.feet + const Vector3(0, 1.62, 0),
          yaw: MenuPlayer.start.yaw,
        ),
        models: WorldModels.none,
        memory: StageMemory(),
      ),
      by: MenuPlayer.start,
    );
    final String? look = way.first == 'variants'
        ? run.menu!.variants[int.parse(way[1])].id
        : null;
    final List<MenuPart> parts = <MenuPart>[
      for (final MenuPart part in shown.parts)
        if (part.item.authoringId == id) part,
    ];
    if (shown.isHidden) {
      _nothing = 'The menu does not show for this player.';
    } else if (run.look?.id != look) {
      _nothing =
          'This player gets the look ${run.look?.id ?? 'Default'} of the menu.';
    } else if (parts.isEmpty) {
      _nothing = 'This part does not show for this player.';
    }
    if (_nothing != null) return;
    final int entry = _call.whole('entry') ?? 0;
    if (entry >= parts.length) {
      throw Refusal('$_at has only ${parts.length} to press here.');
    }
    final MenuPart part = parts[entry];
    if (!part.takes) throw Refusal('$_at takes no press.');
    final String menu = run.id!;
    final List<StageEvent> events = run.pressPart(
      part.id,
      second: _click.endsWith('right_click'),
      shift: _click.startsWith('shift_'),
    );
    if (part.item.component.data is HuiFieldData) {
      for (final PromptEvent asks in events.whereType<PromptEvent>()) {
        _say(asks.action, 0, run.values);
      }
    }
    if (run.id == menu) return;
    _behaviors.fire(BehaviorEvent.menu('menu_close', menu), 0);
    if (run.id case final String next) {
      _behaviors.fire(BehaviorEvent.menu('menu_open', next), 0);
    }
  }

  void _pressed(MenuPressed press) {
    if (press.turnsOn case final bool on) {
      _runs = on ? 'trueActions' : 'falseActions';
    }
    if (press.sets case (final String name, final Object value)) {
      _add(<String, Object?>{
        'tick': 0,
        'sets': <String, Object?>{'session.$name': _plain(value)},
      });
    }
    _behaviors.fire(BehaviorEvent.menu('menu_click', press.menu, press.id), 0);
  }

  /// Starts the entry [index], or only [actions] in it.
  void _trigger(GlossBehaviorDoc behavior, int index, List<Object?>? actions) {
    final GlossBehaviorEntry entry = behavior.on[index];
    final Map<String, Object> given = _given(const <String>{'args', 'state'});
    _declare(given);
    final BehaviorEvent usual = BehaviorEvent.sampleOf(
      entry,
      _session.sample.world,
    );
    _isOwn = true;
    final bool ran = _behaviors.run(
      (
        id: _reading.runtimeId,
        doc: actions == null
            ? behavior
            : GlossBehaviorDoc(
                state: behavior.state,
                extras: behavior.extras,
                on: <GlossBehaviorEntry>[
                  GlossBehaviorEntry(
                    trigger: entry.trigger,
                    actions: actions.whereType<Json>().toList(),
                  ),
                ],
              ),
      ),
      actions == null ? index : 0,
      BehaviorEvent(
        usual.trigger,
        args: <String, Object>{
          ...usual.args,
          for (final MapEntry<String, Object> each in _of(
            'args',
            given,
          ).entries)
            each.key.substring('args.'.length): each.value,
        },
        selector: usual.selector,
        secondary: usual.secondary,
        hasViewer: usual.hasViewer,
      ),
      0,
    );
    if (ran) return;
    final String permission = entry.permission ?? '';
    _nothing =
        permission.isEmpty || _session.sample.permissions.contains(permission)
        ? 'The condition of this entry does not hold for this player.'
        : 'This player does not have the permission $permission.';
  }

  /// The server has one state for all documents, which the behaviors declare.
  void _declare(Map<String, Object> given) {
    for (final NamedBehavior each in _heard()) {
      _isOwn = true;
      _behaviors.run(
        (
          id: each.id,
          doc: GlossBehaviorDoc(
            state: each.doc.state,
            on: <GlossBehaviorEntry>[GlossBehaviorEntry()],
          ),
        ),
        0,
        const BehaviorEvent('join'),
        0,
      );
    }
    _declared = Map<String, Object>.of(_behaviors.state);
    _behaviors.state.addAll(_of('state', given));
  }

  Map<String, Object> _declared = const <String, Object>{};

  void _share(String name, Object? value) {
    for (final Map<String, Object> values in <Map<String, Object>>[
      _behaviors.state,
      ?_menu?.values,
      ?_list?.values,
    ]) {
      value == null ? values.remove(name) : values[name] = value;
    }
  }

  /// Runs [actions] as a click on what has them does.
  void _run(List<Object?> actions, List<String> way) {
    final Map<String, Object> given = _given(null);
    late final ActionRun run;
    run = _list = ActionRun(
      scope: (Map<String, Object> more) => _session.sample.condition(
        more: <String, Object>{...GameText.knownOf(_session, _store), ...more},
      ),
      texts: (Map<String, Object> more) =>
          GameText.samplesOf(_session, _store, more: more),
      name: _session.sample.name,
      named: switch (_file['actions']) {
        final Json named => named,
        _ => const <String, Object?>{},
      },
      answer: (StageEvent _, double _) {},
      onWorld: _behaviors.happens,
      ran: (Json action, double tick) => _say(action, tick, run.values),
    );
    if (_reading.model case final HuiMenu menu) {
      run.values.addAll(menuExpressionSamples(menu).values);
    }
    _declare(given);
    run.values
      ..addAll(_behaviors.state)
      ..addAll(_of('session', given));
    if (_reading.model is GlossInventoryDoc &&
        way.length > 1 &&
        way.first == 'slots') {
      _behaviors.fire(
        BehaviorEvent.menu('inventory_click', _reading.runtimeId, way[1]),
        0,
      );
    }
    run.start(actions, owner: _at, trigger: _click, own: given);
  }

  /// The actions at the place, of which one can be a single one.
  List<Object?> _actions(Object? here) {
    final List<String> way = partsOf(_at);
    final bool isInside = way.any(_lists.contains);
    switch (here) {
      case final List<Object?> list when isInside:
        return list;
      case {'type': String()}
          when isInside &&
              way.length > 1 &&
              int.tryParse(way.last) != null &&
              _lists.contains(way[way.length - 2]):
        return <Object?>[here];
      case {'trueActions': final List<Object?> list}:
        _runs = 'trueActions';
        return list;
      case {'actions': final List<Object?> list}:
        return list;
      case _:
        throw Refusal(
          'Nothing at $_at can be pressed or started. gloss_play without at names the places that can.',
        );
    }
  }

  /// The values of the call. [groups] are the first parts of the names that
  /// something reads here, null for any.
  Map<String, Object> _given(Set<String>? groups) {
    final Object? values = _call.arguments['values'];
    if (values == null) return const <String, Object>{};
    if (values is! Json) throw const Refusal('values is an object.');
    return <String, Object>{
      for (final MapEntry<String, Object?> each in values.entries)
        if (groups != null && !groups.contains(each.key.split('.').first))
          each.key: throw Refusal(
            'Nothing reads ${each.key} here. Names begin with ${groups.join('. or ')}.',
          )
        else
          each.key: switch (each.value) {
            final num number => number.toDouble(),
            final Object value when value is String || value is bool => value,
            _ => throw Refusal(
              'values/${each.key} is a text, a number, true or false.',
            ),
          },
    };
  }

  static Map<String, Object> _of(String group, Map<String, Object> values) =>
      <String, Object>{
        for (final MapEntry<String, Object> each in values.entries)
          if (each.key.startsWith('$group.')) each.key: each.value,
      };

  // --- what comes of it -----------------------------------------------------------

  /// Whether the entry that starts next is the one that was asked for.
  bool _isOwn = false;

  /// Whether the behaviors are asked for their intervals, which do not belong
  /// to a press.
  bool _asksIntervals = false;

  List<NamedBehavior> _heard() {
    if (_asksIntervals) {
      _asksIntervals = false;
      return const <NamedBehavior>[];
    }
    return <NamedBehavior>[
      for (final MapEntry<String, GlossBehaviorDoc> each
          in _documents.of<GlossBehaviorDoc>().entries)
        (id: each.key, doc: each.value),
    ];
  }

  bool get _waits =>
      _behaviors.waits || (_menu?.waits ?? false) || (_list?.waits ?? false);

  void _follow() {
    final int last = _call.whole('ticks') ?? _minute;
    while (_tick < last && _waits) {
      _tick++;
      final double now = _tick.toDouble();
      _session.playback.seek(now);
      _menu?.reach(now);
      _list?.reach(now);
      _asksIntervals = true;
      _behaviors.step(_tick);
    }
  }

  /// A `take` finds what it asks for, unless the sample says otherwise.
  bool _inWorld(WorldEvent event, double tick) =>
      event.type != 'take' ||
      !_session.sample.extra<bool>(_document.kind, MenuPlay.isPoor);

  void _started(String id, int entry) {
    if (_isOwn) {
      _isOwn = false;
      return;
    }
    _add(<String, Object?>{
      'tick': _tick,
      'starts': _files.pathOf(_documents.named<GlossBehaviorDoc>(id)!.document),
      'at': '/on/$entry',
    });
  }

  /// These have decided already that it runs.
  static const Set<String> _asked = <String>{
    'when',
    'trigger',
    'cooldownTicks',
  };

  void _say(Json action, double tick, Map<String, Object> values) {
    final String? name = switch (action['type']) {
      'setSession' => 'session.${action['var']}',
      'setState' || 'addState' || 'clearState' => 'state.${action['key']}',
      _ => null,
    };
    if (name != null && name.startsWith('state.')) {
      _share(name, values[name] ?? _declared[name]);
    }
    _add(<String, Object?>{
      'tick': tick.round(),
      for (final MapEntry<String, Object?> each in action.entries)
        if (!_asked.contains(each.key)) each.key: _plain(each.value),
      if (values[name] case final Object value)
        'sets': <String, Object?>{name!: _plain(value)},
    });
  }

  void _add(Json step) {
    if (_steps.length == _most) throw const _Enough();
    _steps.add(step);
  }

  static Object? _plain(Object? value) =>
      value is double && value == value.roundToDouble() ? value.round() : value;
}
