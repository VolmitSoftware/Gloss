part of 'menu_run.dart';

/// Who has a menu open: his feet, and where he looks to.
typedef MenuViewer = ({Vector3 feet, double yaw});

/// Why a menu is closed.
enum MenuEnd { action, distance, death, teleport }

/// A press on a component, before its actions run.
final class MenuPressed {
  const MenuPressed(
    this.part, {
    required this.menu,
    required this.look,
    required this.tick,
    required this.trigger,
    this.turnsOn,
    this.sets,
  });

  final MenuPart part;
  final String menu;

  /// Null for Default.
  final String? look;

  /// Of the server clock.
  final double tick;

  /// `left_click`, `shift_right_click`.
  final String trigger;

  /// The side that a toggle goes to.
  final bool? turnsOn;

  /// The variable of a slider or of tabs, and its new value.
  final (String, Object)? sets;

  String get id => part.id;
}

/// What an open menu shows at one moment.
final class MenuShot {
  const MenuShot({
    this.things = const <StageThing>[],
    this.parts = const <MenuPart>[],
    this.keys = const <String, String>{},
    this.over,
    this.isHidden = false,
    this.moves = false,
  });

  final List<StageThing> things;
  final List<MenuPart> parts;

  /// The first thing of each component, by its id.
  final Map<String, String> keys;

  /// Where the displays stand that make up the icon of [part].
  List<Vector3> entitiesOf(MenuPart part) {
    final String? first = keys[part.id];
    if (first == null) return const <Vector3>[];
    final String key = first.endsWith('/0')
        ? first.substring(0, first.length - 2)
        : first;
    return <Vector3>[
      for (final StageThing thing in things)
        if (thing.key == key || _isRow(thing.key, key))
          if (thing case WorldText(:final Vector3 place))
            place
          else if (thing case Figure(:final Matrix4 place))
            place.translation,
    ];
  }

  static bool _isRow(String key, String of) =>
      key.startsWith('$of/') &&
      int.tryParse(key.substring(of.length + 1)) != null;

  /// The component that the look meets first.
  final String? over;

  /// Whether the show condition of the menu is false.
  final bool isHidden;

  /// Whether it looks different a moment later.
  final bool moves;
}

/// A text as an icon has read it last.
final class _Reading {
  _Reading(this.text, this.tick, this.every, this.changes, this.result);

  final String text;
  final int tick, every;

  /// The changes that it knows of.
  final int changes;
  final McTextResult result;
}

/// How one component answers to the look, and where the client has its icon.
final class _Lean {
  int _ticks = 0, _looked = 0;
  bool _leans = false, _waits = false, _glides = false;
  Vector3? _at, _was;
  double _size = 1, _wasSize = 1;

  /// The lines of its tooltip while that hangs there.
  McTextResult? tip;

  bool get moves => _leans || _waits || _glides;

  Vector3? shown(double share) =>
      _was == null || _at == null ? _at : _was! + (_at! - _was!) * share;
  double shownSize(double share) => _wasSize + (_size - _wasSize) * share;

  void step(
    MenuPart part,
    Vector3 eyes,
    Ray3? aim, {
    required bool plays,
    required bool passes,
    required McTextResult Function(MenuPart part, MenuTooltip tip) read,
  }) {
    final (
      double modifier,
      int duration,
      HuiHoverEasing easing,
    ) = switch (part.item.component.data) {
      HuiButtonData(
        :final double highlightModifier,
        :final int hoverDurationTicks,
        :final HuiHoverEasing hoverEasing,
      ) ||
      HuiToggleData(
        :final double highlightModifier,
        :final int hoverDurationTicks,
        :final HuiHoverEasing hoverEasing,
      ) => (highlightModifier, hoverDurationTicks, hoverEasing),
      _ => (0, 0, HuiHoverEasing.linear),
    };
    final bool looked = aim != null && part.hit(aim) != null;
    final int end = looked ? math.max(1, duration) : 0;
    if (!plays) {
      _ticks = end;
    } else if (passes) {
      _ticks = hoverAfter(_ticks, duration, looked: looked);
    }
    _leans = _ticks != end;
    if (!looked) {
      _looked = 0;
    } else if (passes) {
      _looked++;
    }
    _tell(part, looked: looked, plays: plays, read: read);

    final Vector3 push =
        part.plane.towards(eyes, part.billboard).normal *
        (modifier *
            part.place.scale *
            part.size *
            hoverShare(_ticks, duration, easing));
    final Vector3 to = part.at + push;
    final int glide = plays ? part.item.motion?.ticks ?? 0 : 0;
    if (glide <= 0 || _at == null) {
      _was = _at = to;
      _wasSize = _size = part.size;
      _glides = false;
      return;
    }
    if (!passes) return;
    // The client starts its way over with every teleport, so it comes nearer
    // by one part of [glide] with each tick.
    _was = _at;
    _wasSize = _size;
    _at = _at! + (to - _at!) * (1 / glide);
    _size += (part.size - _size) / glide;
    _glides = (to - _at!).length > 1e-4 || (part.size - _size).abs() > 1e-4;
  }

  void _tell(
    MenuPart part, {
    required bool looked,
    required bool plays,
    required McTextResult Function(MenuPart part, MenuTooltip tip) read,
  }) {
    final MenuTooltip? tooltip = looked
        ? MenuTooltip.of(part.item.component.data)
        : null;
    if (tooltip == null) {
      tip = null;
      _waits = false;
      return;
    }
    _waits = plays && _looked < tooltip.delay;
    if (!_waits) tip ??= read(part, tooltip);
  }
}

/// Whether the menu looks different a moment later although nobody does
/// anything: its conditions, its motions and its icons.
bool _changesByItself(HuiMenu menu, List<HuiComponent> components) =>
    _followsTime(menu.extras['show']) ||
    menu.variants.any((HuiMenuVariant look) => _followsTime(look.when)) ||
    components.any(
      (HuiComponent component) =>
          _followsTime(component.extras['show']) ||
          switch (component.extras['motion']) {
            final Map<String, Object?> motion => glossMotionValueKeys.any(
              (String key) => _followsTime(motion[key]),
            ),
            _ => false,
          } ||
          _iconsOf(component.data).any(_iconFollowsTime),
    );

bool _followsTime(Object? expression) =>
    expression is String && expression.contains('time.');

Iterable<HuiIcon?> _iconsOf(HuiComponentData? data) => switch (data) {
  HuiButtonData(:final HuiIcon? icon) => <HuiIcon?>[icon],
  HuiDecorationData(:final HuiIcon? icon) => <HuiIcon?>[icon],
  HuiToggleData(:final HuiIcon? trueIcon, :final HuiIcon? falseIcon) =>
    <HuiIcon?>[trueIcon, falseIcon],
  HuiListData(:final HuiComponentData? template) => _iconsOf(template),
  HuiSliderData(:final String? label) ||
  HuiFieldData(:final String? label) => <HuiIcon?>[HuiTextIcon(label ?? '')],
  HuiTabsData(:final List<HuiTab>? tabs) => <HuiIcon?>[
    for (final HuiTab tab in tabs ?? const <HuiTab>[])
      HuiTextIcon(tab.label ?? ''),
  ],
  null => const <HuiIcon?>[],
};

bool _iconFollowsTime(HuiIcon? icon) => switch (icon) {
  HuiAnimatedImageIcon(:final List<String> source) => source.length > 1,
  HuiTextIcon(:final String text) => glossTextRequiresFastRefresh(text),
  HuiEntityIcon() => true,
  _ => false,
};
