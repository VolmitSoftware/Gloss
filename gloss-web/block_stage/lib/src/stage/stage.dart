import '../ground/ground.dart';
import '../mesh/mesh.dart';
import '../particles/particle_field.dart';
import '../sky/stage_sky.dart';
import '../text/game_font.dart';
import '../text/text_layout.dart';
import '../text/text_mesh.dart';
import 'flame_mesh.dart';
import 'things.dart';

/// What stands in one place of the world, thing by thing.
final class Stage {
  Stage({GameFont? font, this.particles = ParticleSheet.empty})
    : font = font ?? GameFont();

  /// Change it with [lettersChanged] when it learned new letters.
  final GameFont font;
  final ParticleSheet particles;

  /// Null leaves the canvas clear behind the things.
  StageSky? sky;
  Ground? ground;

  final Map<String, StageSlot> _slots = <String, StageSlot>{};

  Iterable<StageThing> get things =>
      _slots.values.map((StageSlot slot) => slot.thing);
  Iterable<StageSlot> get slots => _slots.values;

  StageThing? operator [](String key) => _slots[key]?.thing;

  void put(StageThing thing) =>
      _slots[thing.key] = StageSlot(this, thing, _slots[thing.key]);

  void remove(String key) => _slots.remove(key);

  /// Removes everything whose key starts with [prefix].
  void clear([String prefix = '']) => _slots.removeWhere(
    (String key, StageSlot slot) => key.startsWith(prefix),
  );

  void lettersChanged() {
    for (final StageSlot slot in _slots.values) {
      slot.forget();
    }
  }
}

/// A thing with what was worked out for it.
final class StageSlot {
  StageSlot(this._stage, this.thing, StageSlot? before) {
    final StageThing now = thing;
    final StageThing? old = before?.thing;
    if (now is WorldText && old is WorldText && now.sameLetters(old)) {
      _layout = before!._layout;
      _letters = before._letters;
      _roll = before._roll;
    }
    if (identical(now, old)) _field = before!._field;
    if (now is Figure && old is Figure) {
      final Flames? a = now.flames, b = old.flames;
      if (a?.width == b?.width && a?.height == b?.height) {
        _flames = before!._flames;
      }
    }
  }

  final Stage _stage;
  final StageThing thing;

  TextLayout? _layout;
  Map<String, Mesh>? _letters;
  int _roll = 0;
  ParticleField? _field;
  Mesh? _flames;

  Mesh flamesOf(Flames flames) => _flames ??= flameMesh(flames);

  void forget() {
    _layout = null;
    _letters = null;
  }

  TextLayout layoutOf(WorldText text) => _layout ??= TextLayout.of(
    text.rows,
    _stage.font,
    lineWidth: text.lineWidth,
    align: text.align,
  );

  /// Left, top, right and bottom of the plate in font pixels.
  static List<double> plateOf(TextLayout layout) => <double>[
    -1,
    -1,
    layout.width,
    layout.height,
  ];

  static double originX(WorldText text, TextLayout layout) =>
      (text.tag ? 0 : 1) - layout.width / 2;

  static double originY(WorldText text, TextLayout layout) =>
      text.tag ? 0 : layout.height;

  /// Obfuscated letters are picked again [_scrambles] times a tick.
  static const int _scrambles = 3;

  Map<String, Mesh> lettersOf(WorldText text, double time) {
    final TextLayout layout = layoutOf(text);
    final int roll = layout.obfuscated ? (time * _scrambles).floor() : 0;
    final Map<String, Mesh>? known = _letters;
    if (known != null && roll == _roll) return known;
    _roll = roll;
    return _letters = textMeshes(
      layout,
      _stage.font,
      plate: text.plate,
      shadow: text.shadow,
      plateRect: plateOf(layout),
      scramble: roll,
      originX: originX(text, layout),
      originY: originY(text, layout),
    );
  }

  ParticleField fieldOf(ParticleSource source) => _field ??= ParticleField(
    type: source.type,
    look: source.look,
    births: (int tick) =>
        tick < source.until ? source.births(tick) : const <Never>[],
    seed: source.seed,
    sheet: _stage.particles,
    surface: _stage.ground?.surfaceBelow,
  );
}
