import 'package:arcane_ui/arcane_ui.dart';

import '../state/notifier.dart';
import 'brush.dart';
import 'world_controller.dart';

/// What the page draws by itself, because no box can. `web/lib/slots.dart`
/// registers the other halves; a test has none and draws nothing there.
const Slot<DrawnPicture> pictureSlot = Slot<DrawnPicture>('gloss.picture');
const Slot<WorldPicture> worldSlot = Slot<WorldPicture>('gloss.world');
const Slot<Sprite> spriteSlot = Slot<Sprite>('gloss.sprite');

enum StageCursor {
  arrow,
  pointer,
  text,
  move,
  grab,
  grabbing,
  crosshair,
  resizeHorizontal,
  resizeVertical,
  resizeDown,
  resizeUp,
}

/// A picture that is painted. The page owns the pixels, the density of the
/// screen and the frames, and paints once per frame at most.
final class DrawnPicture {
  const DrawnPicture({
    required this.label,
    required this.repaint,
    required this.paint,
    this.input = const StageInput(),
    this.cursor,
    this.inverts = false,
  });

  /// Describes the picture. Empty for one that only decorates.
  final String label;

  /// Tells when the picture has to be painted again. A new [DrawnPicture]
  /// paints as well.
  final Listenable repaint;
  final void Function(Brush brush, double width, double height) paint;
  final StageInput input;

  /// Read after every paint and every move of the pointer.
  final StageCursor Function()? cursor;

  /// Turns the colours under it around, as the crosshair of the game does.
  final bool inverts;
}

final class StagePoint {
  const StagePoint(
    this.x,
    this.y, {
    this.button = 0,
    this.presses = 1,
    this.shift = false,
    this.alt = false,
    this.mod = false,
    this.touch = false,
  });

  /// From the top left corner, in CSS pixels.
  final double x, y;

  /// 0 is the main one, 1 the wheel, 2 the one for menus.
  final int button;

  /// 2 for a double press.
  final int presses;
  final bool shift, alt, mod, touch;
}

/// What a stage does with the pointer and the keys. Without any of it the
/// picture takes neither.
final class StageInput {
  const StageInput({
    this.onPress,
    this.onMove,
    this.onHover,
    this.onMenu,
    this.onRelease,
    this.onLeave,
    this.onTravel,
    this.onLook,
    this.onHeld,
    this.onKey,
    this.onDown,
  });

  /// [onMove] comes between a press and its release, also outside the
  /// picture; [onHover] while no button is down.
  final void Function(StagePoint at)? onPress, onMove, onHover, onMenu;

  /// Null when the browser took the gesture away.
  final void Function(StagePoint? at)? onRelease;
  final void Function()? onLeave;

  /// Two fingers or a wheel: where, how far they went, and by how much they
  /// zoom. A wheel only zooms.
  final void Function(StagePoint at, double dx, double dy, double zoom)?
  onTravel;

  /// Turning the view with a held mouse, and whether it is held.
  final void Function(double dx, double dy)? onLook;
  final void Function(bool held, {bool refused})? onHeld;

  /// A key while the picture has the focus. True when the stage used it, and
  /// then nothing above it hears of it.
  final bool Function(KeyPress key)? onKey;

  /// `space`, `shift`, `tab`, the arrows and the letters that are down now, in
  /// small letters.
  /// Empty as soon as the focus or the window is left.
  final void Function(Set<String> down)? onDown;

  bool get isEmpty =>
      onPress == null &&
      onMove == null &&
      onHover == null &&
      onMenu == null &&
      onTravel == null &&
      onLook == null &&
      onKey == null &&
      onDown == null;
}

/// The world, and what of it can be reached without a pointer.
final class WorldPicture {
  const WorldPicture({
    required this.label,
    required this.world,
    this.marks = const <WorldMark>[],
    this.input = const StageInput(),
    this.cursor,
    this.stills = true,
  });

  final String label;
  final WorldController world;

  final List<WorldMark> marks;
  final StageInput input;

  /// Read after every frame and every move of the pointer.
  final StageCursor Function()? cursor;

  /// Whether a picture of the meadow stands there until the world is drawn. A
  /// world without a sky never has one, and shows what lies under it.
  final bool stills;
}

/// An empty box over a thing of the world: its text for a screen reader, and a
/// place for the focus when it answers a press. It follows the picture without
/// being built.
final class WorldMark {
  const WorldMark(this.key, this.label, {this.onPress});

  /// The key of the thing.
  final String key;
  final String label;
  final void Function()? onPress;

  @override
  bool operator ==(Object other) =>
      other is WorldMark &&
      other.key == key &&
      other.label == label &&
      (other.onPress == null) == (onPress == null);

  @override
  int get hashCode => Object.hash(key, label);
}

/// Part of a picture file, drawn with hard pixel edges.
final class Sprite {
  const Sprite(this.path, {required this.label, this.part, this.size = 16});

  /// Empty for a picture beside its name.
  final String label;

  /// A shipped file or a data address.
  final String path;

  /// In pixels of the file; the whole of it when null.
  final ({double x, double y, double width, double height})? part;
  final double size;
}
