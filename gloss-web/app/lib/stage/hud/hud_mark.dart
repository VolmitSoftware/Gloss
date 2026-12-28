import '../slots.dart' show StageCursor;
import 'hud_font.dart';
import 'hud_text.dart';

/// One thing that is painted on the player's screen. All numbers are pixels of
/// the game, from the upper left corner.
sealed class HudMark {
  const HudMark(this.x, this.y);

  final int x, y;

  /// What makes two marks look the same.
  List<Object?> get values;

  @override
  bool operator ==(Object other) =>
      other is HudMark &&
      other.runtimeType == runtimeType &&
      _same(values, other.values);

  @override
  int get hashCode => Object.hashAll(values);

  @override
  String toString() => '$runtimeType$values';

  static bool _same(List<Object?> a, List<Object?> b) {
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A plate of one colour, or of one that turns into [below] downwards.
/// Colours are `0xAARRGGBB`.
final class HudFill extends HudMark {
  const HudFill(
    super.x,
    super.y,
    this.width,
    this.height,
    this.color, {
    this.below,
  });

  final int width, height, color;
  final int? below;

  @override
  List<Object?> get values => <Object?>[x, y, width, height, color, below];
}

final class HudImage extends HudMark {
  const HudImage(
    this.sprite,
    super.x,
    super.y, {
    this.width,
    this.height,
    this.cut,
    this.top = 0,
    this.alpha = 1,
    this.tint,
  });

  /// The name of the sprite in the pack.
  final String sprite;

  /// The size of the sprite itself when null. A sprite without a border is
  /// stretched to both, and cut off at [height] alone.
  final int? width, height;

  /// Draws only this many of its pixels from the left, or null for all.
  final int? cut;

  /// The row of the sprite that comes first, for a window in two parts.
  final int top;
  final double alpha;

  /// `0xRRGGBB`, multiplied with the sprite.
  final int? tint;

  @override
  List<Object?> get values => <Object?>[
    sprite,
    x,
    y,
    width,
    height,
    cut,
    top,
    alpha,
    tint,
  ];
}

/// A picture that is not in the pack of the screen: an item, a favicon.
final class HudPicture extends HudMark {
  const HudPicture(
    this.address,
    super.x,
    super.y,
    this.width,
    this.height, {
    this.tint,
  });

  final String address;
  final int width, height;

  /// `0xRRGGBB`, multiplied with it. Only for an image of the workspace.
  final int? tint;

  @override
  List<Object?> get values => <Object?>[address, x, y, width, height, tint];
}

final class HudWords extends HudMark {
  const HudWords(
    this.line,
    super.x,
    super.y, {
    this.scale = 1,
    this.shadow = true,
    this.alpha = 1,
    this.tick = 0,
  });

  final HudLine line;
  final double scale;
  final bool shadow;
  final double alpha;

  /// Obfuscated letters change with it.
  final int tick;

  @override
  List<Object?> get values => <Object?>[line, x, y, scale, shadow, alpha, tick];
}

/// Everything until the matching [HudUncrop] stays inside.
final class HudCrop extends HudMark {
  const HudCrop(super.x, super.y, this.width, this.height);

  final int width, height;

  @override
  List<Object?> get values => <Object?>[x, y, width, height];
}

final class HudUncrop extends HudMark {
  const HudUncrop() : super(0, 0);

  @override
  List<Object?> get values => const <Object?>[];
}

/// A place on the screen that takes the pointer.
final class HudSpot {
  const HudSpot(
    this.id,
    this.x,
    this.y,
    this.width,
    this.height, {
    this.label,
    this.pressed,
    this.cursor = StageCursor.pointer,
    this.onPress,
  });

  /// What is there: a part of the document, a slot, a line of the chat.
  final Object id;
  final int x, y, width, height;

  /// The name for the keyboard and for screen readers, which do not reach a
  /// spot without one.
  final String? label;

  /// Whether what it opens is open. Null for what does not open anything.
  final bool? pressed;
  final StageCursor cursor;

  /// What a press here does, when the screen itself takes none. Spots that
  /// differ in nothing else count as the same.
  final void Function()? onPress;

  HudSpot pressing(void Function() onPress) => HudSpot(
    id,
    x,
    y,
    width,
    height,
    label: label,
    pressed: pressed,
    cursor: cursor,
    onPress: onPress,
  );

  bool holds(double atX, double atY) =>
      atX >= x && atY >= y && atX < x + width && atY < y + height;

  @override
  bool operator ==(Object other) =>
      other is HudSpot &&
      other.id == id &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.label == label &&
      other.pressed == pressed &&
      other.cursor == cursor;

  @override
  int get hashCode => Object.hash(id, x, y, width, height, label);
}

/// Where the parts of the screen put what they draw.
final class HudSheet {
  HudSheet(this.font, this.width, this.height, {this.tick = 0, this.pointer});

  final HudFont font;
  final int width, height;

  /// The tick of the game, for what blinks, shakes or is obfuscated.
  final int tick;

  /// Where the pointer is, for what the game shows under it.
  final ({double x, double y})? pointer;

  final List<HudMark> marks = <HudMark>[];

  /// How many of [marks] lie behind a window that blurs them.
  int behind = 0;

  /// The last one that holds a point is on top.
  final List<HudSpot> spots = <HudSpot>[];

  int get middle => width ~/ 2;

  void fill(int x, int y, int width, int height, int color, {int? below}) =>
      marks.add(HudFill(x, y, width, height, color, below: below));

  void image(
    String sprite,
    int x,
    int y, {
    int? width,
    int? height,
    int? cut,
    int top = 0,
    double alpha = 1,
    int? tint,
  }) => marks.add(
    HudImage(
      sprite,
      x,
      y,
      width: width,
      height: height,
      cut: cut,
      top: top,
      alpha: alpha,
      tint: tint,
    ),
  );

  void picture(
    String address,
    int x,
    int y,
    int width,
    int height, {
    int? tint,
  }) => marks.add(HudPicture(address, x, y, width, height, tint: tint));

  void words(
    HudLine line,
    int x,
    int y, {
    double scale = 1,
    bool shadow = true,
    double alpha = 1,
  }) {
    if (line.isEmpty || alpha <= 0) return;
    marks.add(
      HudWords(
        line,
        x,
        y,
        scale: scale,
        shadow: shadow,
        alpha: alpha,
        tick: line.scrambles ? tick : 0,
      ),
    );
  }

  /// The spots of the runs that answer a press.
  void tagged(HudLine line, int x, int y) {
    double left = x.toDouble();
    for (int i = 0; i < line.runs.length; i++) {
      final Object? tag = line.runs[i].tag;
      double width = font.widthOfRun(line.runs[i]);
      String text = line.runs[i].text;
      while (tag != null &&
          i + 1 < line.runs.length &&
          line.runs[i + 1].tag == tag) {
        i++;
        width += font.widthOfRun(line.runs[i]);
        text += line.runs[i].text;
      }
      if (tag != null) {
        spot(tag, left.floor(), y - 1, width.ceil(), 9, label: text);
      }
      left += width;
    }
  }

  /// With its middle at [x], as `centeredText` does.
  void centered(HudLine line, int x, int y, {bool shadow = true}) =>
      words(line, x - font.width(line) ~/ 2, y, shadow: shadow);

  void crop(int x, int y, int width, int height, void Function() inside) {
    marks.add(HudCrop(x, y, width, height));
    inside();
    marks.add(const HudUncrop());
  }

  void spot(
    Object id,
    int x,
    int y,
    int width,
    int height, {
    String? label,
    bool? pressed,
    StageCursor cursor = StageCursor.pointer,
    void Function()? onPress,
  }) => spots.add(
    HudSpot(
      id,
      x,
      y,
      width,
      height,
      label: label,
      pressed: pressed,
      cursor: cursor,
      onPress: onPress,
    ),
  );

  HudSpot? at(double x, double y) {
    for (int i = spots.length - 1; i >= 0; i--) {
      if (spots[i].holds(x, y)) return spots[i];
    }
    return null;
  }

  bool hovers(int x, int y, int width, int height) => switch (pointer) {
    (x: final double atX, y: final double atY) =>
      atX >= x && atY >= y && atX < x + width && atY < y + height,
    null => false,
  };
}
