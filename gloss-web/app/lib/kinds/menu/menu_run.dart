import 'dart:convert';
import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/canvas_scene.dart';
import '../../logic/component_motion.dart';
import '../../logic/gloss_text.dart';
import '../../logic/mc_text.dart';
import '../../logic/menu/menu_rules.dart';
import '../../logic/menu_component_expansion.dart';
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../services/image_library.dart';
import '../../stage/hud/action_run.dart';
import '../../stage/hud/screens/screen_run.dart' show ScreenAnswer;
import '../../stage/hud/stage_event.dart';
import '../../stage/playback.dart' show millisecondsPerTick;
import '../../stage/stage_situation.dart';
import '../../state/editor_store.dart';
import '../scoreboard/game_text.dart';
import 'menu_particles.dart';
import 'menu_things.dart';

part 'menu_run_parts.dart';

/// A menu that a player has open. It knows no widget: a stage and a whole
/// world use it the same way.
///
/// ```dart
/// final MenuRun run = MenuRun(menuOf: (String id) => menus[id])
///   ..open('shop', by: (feet: feet, yaw: 180));
/// final MenuShot shot = run.draw(now, by: (feet: feet, yaw: 180), aim: now.aim);
/// final List<StageEvent>? events = run.press(ray);
/// final List<StageEvent> later = run.reach(playback.ticks);
/// ```
///
/// A press runs the actions of the component that the ray meets first. What
/// goes to another menu or closes this one happens in here, everything else
/// comes back as events for the screen of the player. [reach] brings what
/// waited for its tick, [follow] goes on after a prompt or a dialog.
final class MenuRun {
  MenuRun({
    required this.menuOf,
    this.hangs,
    this.key = 'menu',
    this.uiScale = 1,
    this.onPressed,
    this.onOpenedAgain,
    void Function(Map<String, Object?> action, double tick)? ran,
    bool Function(WorldEvent event, double tick)? onWorld,
    double Function()? random,
  }) {
    _actions = ActionRun(
      scope: (Map<String, Object> more) => _textWith(more).person,
      texts: (Map<String, Object> more) =>
          _textWith(more).samplesWith(const <String, Object>{}),
      name: '',
      answer: _answer,
      onWorld: onWorld,
      ran: ran,
      random: random,
    );
  }

  /// The menus of the workspace by their ids.
  final HuiMenu? Function(String id) menuOf;

  /// Where a panel has its menu. Null for one that hangs from the feet of the
  /// player who opened it.
  final MenuPlace Function(HuiMenu menu)? hangs;

  /// What the keys of its things begin with.
  final String key;

  /// The setting `menus.uiScale` of the server.
  double uiScale;

  /// Is told of every press before its actions run.
  void Function(MenuPressed press)? onPressed;

  /// Is told when a change of the document opened the menu again.
  void Function()? onOpenedAgain;

  late final ActionRun _actions;

  // --- which menu ---------------------------------------------------------------

  bool get isOpen => _id != null;
  String? get id => _id;
  String? _id;

  HuiMenu? get menu => _menu;
  HuiMenu? _menu;

  /// The look that is shown, null for Default.
  HuiMenuVariant? get look => _look;
  HuiMenuVariant? _look;

  /// Why it is closed, null while it is open.
  MenuEnd? get end => _end;
  MenuEnd? _end;

  /// Where it hangs. It stays there after it was closed.
  MenuPlace? get place => _place;
  MenuPlace? _place;

  /// Whether the player cannot walk.
  bool get holdsPlayer => isOpen && !_hidden && (_menu?.lockPosition ?? false);

  /// What the document and the presses have set: `session.tab`,
  /// `state.coins`.
  Map<String, Object> get values => _actions.values;

  /// `MenuNavigationHistory`: the menus behind this one.
  final List<String> _before = <String>[];
  String? _root;

  /// Opens [id] for the player [by] with nothing pressed yet. False when the
  /// workspace has no such menu.
  bool open(String id, {required MenuViewer by}) {
    if (menuOf(id) == null) return false;
    _by = by;
    _before.clear();
    _root = id;
    _show(id);
    return true;
  }

  /// Without an [end] nobody closed it: its document is gone.
  void close([MenuEnd? end = MenuEnd.action]) {
    if (!isOpen) return;
    _id = null;
    _end = end;
    _before.clear();
    _parts = const <MenuPart>[];
    _laid = null;
    _leans.clear();
  }

  void died() => (_menu?.closeOnDeath ?? false) ? close(MenuEnd.death) : null;
  void teleported() =>
      (_menu?.closeOnTeleport ?? false) ? close(MenuEnd.teleport) : null;

  late MenuViewer _by;

  MenuPlace placeFor(HuiMenu menu, MenuViewer by) =>
      hangs?.call(menu) ??
      MenuPlace.of(menu.offset, by.feet, yaw: by.yaw, scale: uiScale);

  void _show(String id) {
    final HuiMenu menu = menuOf(id)!;
    _id = id;
    _end = null;
    _menu = menu;
    _place = placeFor(menu, _by);
    _actions
      ..values.removeWhere(
        (String name, Object _) => name.startsWith('session.'),
      )
      ..named = switch (menu.extras['actions']) {
        final Map<String, Object?> named => named,
        _ => const <String, Object?>{},
      };
    _actions.values.addAll(menuExpressionSamples(menu).values);
    _readAtOpen = null;
    _begin();
  }

  /// Another look starts over like another menu, only the values stay.
  void _begin() {
    _parts = const <MenuPart>[];
    _laid = null;
    _toggles.clear();
    _leans.clear();
    _readings.clear();
    _opened = null;
    _builtFor = null;
    _changes++;
  }

  // --- one moment ---------------------------------------------------------------

  StageSituation? _now;
  int _tick = -1;
  bool _hidden = false, _rests = true;
  Ray3? _aim;

  /// The components that are there, the first one first.
  List<MenuPart> get parts => _parts;
  List<MenuPart> _parts = const <MenuPart>[];
  CanvasScene? _scene;
  Object? _builtFor;

  /// What stands in the world at the moment, for the player [by] who looks
  /// along [aim]. Hand in another [of] whenever the document, the workspace or
  /// the sample changed.
  MenuShot draw(
    StageSituation now, {
    required MenuViewer by,
    Ray3? aim,
    Object? of,
  }) {
    _now = now;
    _by = by;
    _actions.name = now.viewer.name;
    if (!isOpen) return const MenuShot();
    final int tick = now.ms ~/ millisecondsPerTick;
    final int passed = tick - _tick;
    if (passed < 0) {
      _leans.clear();
      _readings.clear();
    }
    _tick = tick;
    _read(of);
    if (!isOpen) return const MenuShot();
    // What rested did so for all the ticks that nobody has drawn.
    final int steps = !now.plays || passed < 0 || _rests && passed > 0
        ? 1
        : math.min(passed, _most);
    for (int left = steps; left > 0; left--) {
      _step(left == 1 ? aim : _aim, plays: now.plays);
      if (!isOpen) return const MenuShot();
    }
    _aim = aim;
    if (hangs != null) _place = placeFor(_menu!, by);
    _lay();
    if (steps == 0 || hangs != null) _lean(aim, plays: now.plays);
    return _shot(now);
  }

  /// A page that slept does not catch up with more ticks than this.
  static const int _most = 40;

  /// `MenuSession.tick` for the player at his place.
  void _step(Ray3? aim, {required bool plays}) {
    final HuiMenu menu = _menu!;
    final MenuPlace place = _place!;
    if (hangs == null) {
      if (!menu.lockPosition &&
          !menuStaysOpen(
            (_by.feet - place.origin).length,
            menu.maxDistance,
            place.offset,
          )) {
        return close(MenuEnd.distance);
      }
      if (menu.followPlayer &&
          (place.feet != _by.feet || place.yaw != _by.yaw)) {
        _place = place.moved(_by.feet, _by.yaw);
      }
    }
    _lay();
    _lean(aim, plays: plays, passes: true);
  }

  /// Without [passes] no tick goes by, and only what changed around the
  /// components counts.
  void _lean(Ray3? aim, {required bool plays, bool passes = false}) {
    for (final MenuPart part in _parts) {
      _leans
          .putIfAbsent(part.id, _Lean.new)
          .step(
            part,
            _now!.eye.place,
            aim,
            plays: plays,
            passes: passes,
            read: _readTip,
          );
    }
  }

  void _lay() {
    final CanvasScene? scene = _build();
    if (_laid case (final CanvasScene? last, final MenuPlace at)
        when identical(last, scene) && identical(at, _place)) {
      return;
    }
    _laid = (scene, _place!);
    _parts = scene == null ? const <MenuPart>[] : menuParts(scene, _place!);
    final Set<String> there = <String>{for (final MenuPart it in _parts) it.id};
    _leans.removeWhere((String id, _Lean _) => !there.contains(id));
  }

  (CanvasScene?, MenuPlace)? _laid;

  MenuShot _shot(StageSituation now) {
    final double share = now.plays
        ? now.ms % millisecondsPerTick / millisecondsPerTick
        : 1;
    final ImageLibrary images = now.part.workspace.images;
    final List<StageThing> things = <StageThing>[];
    final Map<String, String> firsts = <String, String>{};
    for (final MenuPart part in _parts) {
      final _Lean lean = _leans[part.id]!;
      final int before = things.length;
      things.addAll(
        partThings(
          '$key/${part.id}',
          part,
          now,
          at: lean.shown(share),
          size: lean.shownSize(share),
          images: images,
          pressable: false,
        ),
      );
      if (things.length > before) firsts[part.id] = things[before].key;
      if (lean.tip case final McTextResult text) {
        things.addAll(
          MenuTooltip.of(part.item.component.data)!
              .things('$key/${part.id}/tooltip', part, text, now),
        );
      }
    }
    _rests = !_leans.values.any((_Lean lean) => lean.moves);
    final Ray3? aim = _aim;
    return MenuShot(
      things: <StageThing>[
        ...things,
        ...menuParticles(
          '$key/particles',
          _parts,
          _look?.particleLayers ?? _menu!.particleLayers,
          place: _place!,
          now: now,
        ),
      ],
      parts: _parts,
      keys: firsts,
      over: aim == null ? null : partAlong(aim, _parts)?.id,
      isHidden: _hidden,
      moves: _sceneMoves || !_rests || _isStale || _actions.waits,
    );
  }

  /// Where the icon of [id] is drawn, [share] of a tick after the last one.
  Vector3? shownAt(String id) {
    final StageSituation? now = _now;
    return _leans[id]?.shown(
      now == null || !now.plays
          ? 1
          : now.ms % millisecondsPerTick / millisecondsPerTick,
    );
  }

  // --- what the document says -----------------------------------------------------

  Object? _of;
  int _changes = 0;
  final McTextCache _texts = McTextCache();
  final ImageCharCache _characters = ImageCharCache();
  int _images = -1;
  List<ExpandedMenuComponent>? _opened;
  final Map<String, bool> _toggles = <String, bool>{};
  final Map<String, _Lean> _leans = <String, _Lean>{};
  final Map<String, _Reading> _readings = <String, _Reading>{};
  bool _sceneMoves = false;

  GameText _textWith(Map<String, Object> values) =>
      GameText(_now!.part, _now!.ms, values: values);

  EditorStore get _store => _now!.part.workspace.store;

  /// Reads the document again after a change, and picks the look.
  void _read(Object? of) {
    if (of != _of || _readAtOpen == null) {
      _of = of;
      _changes++;
      _opened = null;
      final HuiMenu? menu = menuOf(_id!);
      if (menu == null) return close(null);
      _menu = menu;
      _pickLook();
      final String written = _writtenAtOpen();
      final bool again = _readAtOpen != null && _readAtOpen != written;
      if (again) {
        _show(_id!);
        onOpenedAgain?.call();
        _pickLook();
      }
      _readAtOpen = _writtenAtOpen();
      return;
    }
    if (_menu!.variants.isNotEmpty) _pickLook();
  }

  /// `MenuSession.refreshVariant`.
  void _pickLook() {
    final HuiMenuVariant? next = menuLook(
      _menu!.variants,
      _textWith(values).person,
      nowMs: _now!.ms,
    );
    final bool same = next?.id == _look?.id;
    _look = next;
    if (same) return;
    _begin();
    if (_readAtOpen != null) _readAtOpen = _writtenAtOpen();
  }

  /// What an open menu does not read again (`MenuSession.rebuildComponents`).
  String? _readAtOpen;

  static const Set<String> _shownKeys = <String>{
    'icon',
    'trueIcon',
    'falseIcon',
    'hitbox',
    'tooltip',
    'style',
    'label',
  };

  String _writtenAtOpen() {
    final HuiMenu menu = _menu!;
    return jsonEncode(<Object?>[
      menu.offset.toJson(),
      menu.maxDistance,
      menu.followPlayer,
      menu.lockPosition,
      menu.extras['vars'],
      for (final HuiComponent component in _components)
        <Object?>[
          component.id,
          <String, Object?>{
            for (final MapEntry<String, Object?> entry
                in component.data.toJson().entries)
              if (!_shownKeys.contains(entry.key)) entry.key: entry.value,
          },
        ],
    ]);
  }

  List<HuiComponent> get _components => _look?.components ?? _menu!.components;

  /// Null while its show condition is false.
  CanvasScene? _build() {
    final StageSituation now = _now!;
    final ImageLibrary images = now.part.workspace.images;
    if (images.revision != _images) {
      _images = images.revision;
      _characters.clear();
    }
    final Object wanted = (
      _changes,
      _images,
      now.catalogs,
      uiScale,
      now.plays && !_sceneMoves && !_isStale ? 0 : _tick,
    );
    if (wanted == _builtFor) return _scene;
    final GlossTextExpressionSamples samples = _textWith(values)
        .samplesWith(const <String, Object>{});
    final List<ExpandedMenuComponent> opened = _opened ??= expandMenuComponents(
      _components,
      samples: samples,
    );
    for (final ExpandedMenuComponent it in opened) {
      if (it.component.data case final HuiToggleData toggle) {
        _toggles.putIfAbsent(
          it.component.id,
          () => _opensOn(toggle, withMenuSampleValues(samples, it.values)),
        );
      }
    }
    _hidden = !_textWith(values).shows(_menu!.extras['show']);
    _sceneMoves = _changesByItself(_menu!, _components);
    _scene = _hidden
        ? null
        : buildCanvasScene(
            menu: _menu!,
            opened: opened,
            read: _readText,
            uiScale: _place!.scale,
            trueRender: true,
            togglePreview: (String id) => _toggles[id] ?? false,
            textCache: _texts,
            images: images,
            catalogs: now.catalogs,
            charCache: _characters,
            expressionSamples: samples,
            animationTicks: _tick,
          );
    _builtFor = (
      _changes,
      _images,
      now.catalogs,
      uiScale,
      now.plays && !_sceneMoves && !_isStale ? 0 : _tick,
    );
    return _scene;
  }

  bool _opensOn(HuiToggleData toggle, GlossTextExpressionSamples samples) {
    String read(String text) => _parse(text, samples).renderedText;
    return toggleOpensOn(read(toggle.condition), read(toggle.expectedValue));
  }

  McTextResult _parse(String text, GlossTextExpressionSamples samples) =>
      _texts.parse(
        text,
        animations: _store.workspaceAnimations,
        emoji: _store.workspaceEmoji,
        nowMs: _tick * millisecondsPerTick,
        expressionSamples: samples,
      );

  /// A text is read again after its `refreshTicks`, not with every change of a
  /// value. While the clock stands it is.
  McTextResult _readText(
    String id,
    HuiTextIcon icon,
    int every,
    GlossTextExpressionSamples samples,
  ) {
    final _Reading? kept = _readings[id];
    if (kept != null &&
        kept.text == icon.text &&
        (every == 0 || _now!.plays && _tick - kept.tick < every)) {
      return kept.result;
    }
    final McTextResult result = _parse(icon.text, samples);
    _readings[id] = _Reading(icon.text, _tick, every, _changes, result);
    return result;
  }

  /// Whether some text still shows a value from before a change.
  bool get _isStale => _readings.values.any(
    (_Reading it) => it.every > 0 && it.changes != _changes,
  );

  McTextResult _readTip(MenuPart part, MenuTooltip tip) => _parse(
    tip.icon.text,
    withMenuSampleValues(
      _textWith(values).samplesWith(const <String, Object>{}),
      part.item.values,
    ),
  );

  // --- presses --------------------------------------------------------------------

  /// Presses along [ray]. Null when it meets nothing that takes a press.
  List<StageEvent>? press(Ray3 ray, {bool second = false, bool shift = false}) {
    if (!isOpen || _hidden) return null;
    return switch (partAlong(ray, _parts)) {
      null => null,
      final MenuPart part => pressPart(part.id, second: second, shift: shift),
    };
  }

  /// Whether a press along [ray] does something, [within] so many blocks.
  bool meets(Ray3 ray, {double within = double.infinity}) =>
      (partAlong(ray, _parts)?.hit(ray) ?? double.infinity) < within;

  /// What a press on the component [id] does.
  List<StageEvent> pressPart(
    String id, {
    bool second = false,
    bool shift = false,
  }) {
    final MenuPart? part = _parts
        .where((MenuPart it) => it.id == id)
        .firstOrNull;
    if (part == null) return const <StageEvent>[];
    final String trigger =
        '${shift ? 'shift_' : ''}${second ? 'right' : 'left'}_click';
    final HuiComponentData data = part.item.component.data;
    void tell({bool? turnsOn, (String, Object)? sets}) => onPressed?.call(
      MenuPressed(
        part,
        look: _look?.id,
        menu: _id!,
        tick: _now!.ms / millisecondsPerTick,
        trigger: trigger,
        turnsOn: turnsOn,
        sets: sets,
      ),
    );
    switch (data) {
      case HuiButtonData(:final List<HuiAction> actions):
        tell();
        _start(part, actions, trigger);
      case HuiToggleData():
        final bool on = _toggles[id] ?? false;
        tell(turnsOn: !on);
        final String? menu = _id;
        final bool ended = _start(
          part,
          on ? data.falseActions : data.trueActions,
          trigger,
        );
        if (ended && menu == _id) _toggles[id] = !on;
      case HuiSliderData(variable: final String variable):
        final double value = sliderAfter(
          data,
          values['session.$variable'],
          trigger,
        );
        values['session.$variable'] = value;
        tell(sets: (variable, value));
      case HuiTabsData(variable: final String variable):
        final List<HuiTab> tabs = data.tabs ?? const <HuiTab>[];
        final int at = int.tryParse(id.split('#').last) ?? 0;
        if (at < tabs.length) {
          values['session.$variable'] = tabs[at].id;
          tell(sets: (variable, tabs[at].id));
        }
      case HuiFieldData():
        tell();
        _events.add(_question(part, data));
      default:
        return const <StageEvent>[];
    }
    _changes++;
    return _taken();
  }

  bool _start(MenuPart part, List<HuiAction> actions, String trigger) =>
      _actions.start(
        <Object?>[for (final HuiAction action in actions) action.toJson()],
        owner: '${_id!}/${part.id}',
        trigger: trigger,
        tick: _now!.ms / millisecondsPerTick,
        own: part.item.values,
      );

  /// `FieldComponent.onClick`.
  StageEvent _question(MenuPart part, HuiFieldData field) =>
      PromptEvent(<String, Object?>{
        'type': 'prompt',
        'kind': field.prompt ?? 'sign',
        'var': field.variable ?? '',
        'label': renderGlossLine(
          field.label ?? '',
          expressionSamples: withMenuSampleValues(
            _textWith(values).samplesWith(const <String, Object>{}),
            part.item.values,
          ),
        ).renderedText,
        'initial': switch (values['session.${field.variable}']) {
          null => field.initial ?? '',
          final double number when number == number.truncateToDouble() =>
            number.toStringAsFixed(1),
          final Object value => '$value',
        },
      });

  /// Goes on after the player has answered a prompt or a dialog.
  List<StageEvent> follow(ScreenAnswer answer, double tick) {
    _actions.follow(answer, tick);
    _changes++;
    return _taken();
  }

  /// Brings what waited for a tick until [tick] of the server clock. [skips] is
  /// the one at which the player begins to sneak.
  List<StageEvent> reach(double tick, {bool skips = false}) {
    if (!_actions.waits) return const <StageEvent>[];
    final int before = values.length;
    if (skips) _actions.skip(tick);
    _actions.reach(tick);
    if (_events.isNotEmpty || values.length != before) _changes++;
    return _taken();
  }

  bool get waits => _actions.waits;

  final List<StageEvent> _events = <StageEvent>[];

  List<StageEvent> _taken() {
    final List<StageEvent> events = _events.toList();
    _events.clear();
    return events;
  }

  void _answer(StageEvent event, double tick) {
    switch (event) {
      case CloseEvent() || NavigateEvent(mode: 'close'):
        close();
      case NavigateEvent(mode: 'back'):
        if (_before.isNotEmpty) _show(_before.removeLast());
      case NavigateEvent(mode: 'home'):
        _before.clear();
        if (_root case final String root when menuOf(root) != null) {
          _show(root);
        }
      case NavigateEvent(:final String mode, target: final String target)
          when mode == 'push' || mode == 'replace':
        if (menuOf(target) == null) return;
        if (_id case final String here when mode == 'push') _before.add(here);
        _root ??= target;
        _show(target);
      case NavigateEvent():
        return;
      default:
        _events.add(event);
    }
  }
}
