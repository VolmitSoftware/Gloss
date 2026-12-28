import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' show Matrix4, Vector3;

import '../config/showcase_flavor.dart';
import '../logic/canvas_scene.dart' show huiIsBlockLikeMaterial;
import '../logic/real_drop_stage.dart';
import '../model/gloss_names.dart';
import '../model/gloss_real_drops.dart';
import '../stage/world_meadow.dart' show MeadowPlace;

/// The look of a stack under Gloss, or null while Gloss leaves it to the game.
typedef DropLooks = GlossRealDropPresentation? Function(
  ShowcaseDrop stack, {
  required bool isInWater,
});

ShowcaseDrop counted(ShowcaseDrop stack, int amount) => ShowcaseDrop(
  material: stack.material,
  displayName: stack.displayName,
  amount: amount,
  block: stack.block,
  maxStackSize: stack.maxStackSize,
  contents: stack.contents,
);

/// A stack by the name that a document gives it: `minecraft:diamond`.
ShowcaseDrop stackNamed(String name, [int amount = 1]) {
  final String key = name.trim().toLowerCase();
  final String material = key.substring(key.indexOf(':') + 1);
  for (final ShowcaseDrop known in showcaseDrops) {
    if (known.material == material) return counted(known, amount);
  }
  return ShowcaseDrop(
    material: material,
    displayName: '',
    amount: amount,
    block: huiIsBlockLikeMaterial(material),
  );
}

/// A stack that flies through the meadow or lies there.
final class LyingItem {
  LyingItem._(
    this._items,
    this.number,
    this.stack, {
    required this._feet,
    required this.yaw,
    required this._pitch,
    required this._eyes,
    required this.since,
    required this.free,
    this._spot,
  });

  final WorldItems _items;
  final int number;
  final ShowcaseDrop stack;
  final double yaw, _pitch, _eyes;

  /// Of the one who threw it.
  final Vector3 _feet;

  /// Where it lies from the beginning, or null for one that was thrown.
  final Vector3? _spot;

  /// The tick of the throw, and the first one at which somebody can take it.
  final int since, free;

  String get key => 'item-$number';

  Object? _madeFor;
  late DropStageTimeline _way;
  bool _wet = false;
  GlossRealDropPresentation? _look;

  /// The farthest that it gets along its way before the wall of the pool.
  double _wall = double.infinity;

  /// The look that Gloss gives it, or null for the one of the game.
  GlossRealDropPresentation? get look {
    way;
    return _look;
  }

  bool get isInWater {
    way;
    return _wet;
  }

  /// Its whole flight.
  DropStageTimeline get way {
    if (_madeFor != _items._revision) {
      _madeFor = _items._revision;
      _way = _wayIn(false);
      final DropStageFrame rests = _way.lyingAt(_way.restsAt.toDouble());
      if (_isPool(_along(_start, rests.carrierZ))) {
        _way = _wayIn(true);
        _wall = rests.carrierZ;
        while (_isPool(_along(_start, _wall + _half))) {
          _wall += .05;
        }
      }
    }
    return _way;
  }

  DropStageTimeline _wayIn(bool wet) {
    _wet = wet;
    _look = _items._looks(stack, isInWater: wet);
    return DropStageTimeline(
      GlossRealDropSettingsDoc(presentation: _look),
      stack,
      environment: DropStageEnvironment(water: wet, ledge: wet ? _deep : 0),
      names: _items._names,
      roll: _spot == null ? number : 0,
      height: _eyes - .3,
      pitch: _pitch,
      rest: 600,
    );
  }

  /// The floor of the pool is a block under the grass.
  static const double _deep = 1, _half = .125;

  /// Whether the block at [at] is water, as the meadow has its pool.
  static bool _isPool(Vector3 at) {
    final double x = (at.x.floor() + .5 - MeadowPlace.pool.x) / 4.4;
    final double z = (at.z.floor() + .5 - MeadowPlace.pool.z) / 3.2;
    return x * x + z * z <= 1;
  }

  Vector3 _along(Vector3 from, double far) =>
      Matrix4.placed(from, yaw: yaw).apply(Vector3(0, 0, far));

  /// The feet of the one who threw it.
  Vector3 get _start => switch (_spot) {
    null => _feet,
    final Vector3 spot => _along(
      spot,
      -_way.lyingAt(_way.restsAt + 1).carrierZ,
    ),
  };

  DropStageFrame frameAt(double tick) => way.lyingAt(
    math.max(0, _spot == null ? tick - since : tick - since + _way.restsAt),
  );

  /// Where [frameAt] starts from, on the ground that the item falls to.
  Vector3 feetAt(double tick) {
    final double over = frameAt(tick).carrierZ - _wall;
    final Vector3 from = over > 0 ? _along(_start, -over) : _start;
    return _wet ? from - const Vector3(0, _deep, 0) : from;
  }

  Vector3 placeAt(double tick) {
    final DropStageFrame frame = frameAt(tick);
    return _along(feetAt(tick), frame.carrierZ) + Vector3(0, frame.carrierY, 0);
  }
}

/// The stacks in the hotbar of the player and those on the ground.
final class WorldItems {
  final List<LyingItem> lying = <LyingItem>[];
  final List<ShowcaseDrop?> hotbar = List<ShowcaseDrop?>.filled(9, null);

  int get slot => _slot;
  int _slot = 0;
  set slot(int value) => _slot = value % hotbar.length;

  ShowcaseDrop? get held => hotbar[_slot];

  DropLooks _looks = _game;
  GlossNamesCatalog _names = const GlossNamesCatalog();
  int _revision = 0, _count = 0;

  static GlossRealDropPresentation? _game(
    ShowcaseDrop _, {
    required bool isInWater,
  }) => null;

  /// Takes the looks of the document as it is now. What flies goes on from
  /// where the new look has it.
  void follow(DropLooks looks, GlossNamesCatalog? names) {
    _looks = looks;
    _names = names ?? const GlossNamesCatalog();
    _revision++;
  }

  static const List<(String, int)> _first = <(String, int)>[
    ('wooden_sword', 1),
    ('diamond', 8),
    ('cobblestone', 32),
    ('cherry_log', 16),
  ];
  static const List<(String, int)> _laid = <(String, int)>[
    ('diamond_pickaxe', 1),
    ('oak_planks', 32),
    ('oak_slab', 1),
  ];

  /// As the player finds everything when he joins, with an item on each of
  /// [spots].
  void reset(List<Vector3> spots, int tick) {
    _slot = 0;
    hotbar.fillRange(0, hotbar.length, null);
    for (final (int at, (String name, int amount)) in _first.indexed) {
      hotbar[at] = stackNamed(name, amount);
    }
    lying.clear();
    for (final (int at, Vector3 spot) in spots.indexed) {
      final (String name, int amount) = _laid[at % _laid.length];
      lying.add(
        LyingItem._(
          this,
          _count++,
          stackNamed(name, amount),
          feet: spot,
          spot: spot,
          yaw: at * 115,
          pitch: 0,
          eyes: 1.62,
          since: tick,
          free: tick,
        ),
      );
    }
  }

  /// One of the stack in the hand, thrown by somebody who stands at [feet].
  LyingItem? drop(
    Vector3 feet, {
    required double yaw,
    required double pitch,
    required double eyes,
    required int tick,
  }) {
    final ShowcaseDrop? stack = held;
    if (stack == null) return null;
    _set(_slot, stack.amount - 1);
    return fall(
      counted(stack, 1),
      feet,
      yaw: yaw,
      pitch: pitch,
      eyes: eyes,
      tick: tick,
      free: 40,
    );
  }

  /// Another stack on its way from [feet].
  LyingItem fall(
    ShowcaseDrop stack,
    Vector3 feet, {
    required int tick,
    double yaw = 0,
    double pitch = 0,
    double eyes = 1.62,
    int free = 10,
  }) {
    if (lying.length >= _most) lying.removeAt(0);
    final LyingItem item = LyingItem._(
      this,
      ++_count,
      stack,
      feet: feet,
      yaw: yaw,
      pitch: pitch,
      eyes: eyes,
      since: tick,
      free: tick + free,
    );
    lying.add(item);
    return item;
  }

  /// More of them than this are not drawn at once.
  static const int _most = 24;

  void _set(int slot, int amount) =>
      hotbar[slot] = amount <= 0 ? null : counted(hotbar[slot]!, amount);

  /// Takes what lies around somebody at [feet] (`Player.aiStep`).
  List<ShowcaseDrop> take(Vector3 feet, int tick) {
    final List<ShowcaseDrop> taken = <ShowcaseDrop>[];
    for (final LyingItem item in lying.toList()) {
      if (tick < item.free) continue;
      final Vector3 way = item.placeAt(tick.toDouble()) - feet;
      if (way.x.abs() > _reach ||
          way.z.abs() > _reach ||
          way.y < -.75 ||
          way.y > 2.3) {
        continue;
      }
      final int left = give(item.stack);
      if (left == item.stack.amount) continue;
      lying.remove(item);
      taken.add(counted(item.stack, item.stack.amount - left));
    }
    return taken;
  }

  /// Half a player, one block, and half an item.
  static const double _reach = .3 + 1 + .125;

  /// Puts [stack] into the hotbar. Answers how many did not fit.
  int give(ShowcaseDrop stack) {
    int left = stack.amount;
    for (final (int at, ShowcaseDrop? has) in hotbar.indexed.toList()) {
      if (left == 0 || has == null || has.material != stack.material) continue;
      final int more = math.min(left, has.maxStackSize - has.amount);
      if (more <= 0) continue;
      _set(at, has.amount + more);
      left -= more;
    }
    for (int at = 0; at < hotbar.length && left > 0; at++) {
      if (hotbar[at] != null) continue;
      final int more = math.min(left, stack.maxStackSize);
      hotbar[at] = counted(stack, more);
      left -= more;
    }
    return left;
  }

  /// Puts [amount] of [name] into the hand instead of what is there.
  void hold(String name, int amount) =>
      hotbar[_slot] = amount <= 0 ? null : stackNamed(name, amount);

  /// Takes [amount] of [name] out of the hotbar. Answers how many there were.
  int remove(String name, int amount) {
    final String material = stackNamed(name).material;
    int left = amount;
    for (final (int at, ShowcaseDrop? has) in hotbar.indexed.toList()) {
      if (left == 0 || has?.material != material) continue;
      final int some = math.min(left, has!.amount);
      _set(at, has.amount - some);
      left -= some;
    }
    return amount - left;
  }

  int countOf(String name) {
    final String material = stackNamed(name).material;
    return hotbar.nonNulls
        .where((ShowcaseDrop has) => has.material == material)
        .fold(0, (int sum, ShowcaseDrop has) => sum + has.amount);
  }
}
