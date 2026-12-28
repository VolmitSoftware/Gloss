import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart' show WorkShortcut;

import '../state/notifier.dart';
import 'world_controller.dart';

/// What stands in the place of the picture, or over it.
sealed class StageState {
  const StageState();
}

final class StageReady extends StageState {
  const StageReady();
}

/// Something is on its way. [share] is from 0 to 1.
final class StageWaiting extends StageState {
  const StageWaiting(this.text, {this.share});

  final String text;
  final double? share;
}

/// There is nothing to draw, and why.
final class StageEmpty extends StageState {
  const StageEmpty(this.title, {this.actions = const <Widget>[]});

  final String title;
  final List<Widget> actions;
}

final class StageFailed extends StageState {
  const StageFailed(this.text, {this.actions = const <Widget>[]});

  final String text;
  final List<Widget> actions;
}

/// A line of the bar that changes while something is dragged or looked at,
/// without the stage being built again. It stands in the place of the caption
/// while it has a text.
final class StageNote extends ChangeNotifier {
  StageNote({this.room = 0, this.speaks = true});

  /// The width that the line keeps, in pixels. Tools go into their menu first.
  final double room;

  /// Whether a screen reader hears each change. One that changes with every
  /// step would never stop.
  final bool speaks;

  String? get text => _text;
  String? _text;

  void say(String? text) {
    if (text == _text) return;
    _text = text;
    notifyListeners();
  }
}

/// Zoom and place of a stage, for its bar, its keys and the footer.
abstract interface class StageCamera implements Listenable {
  /// 1 is the size at which the stage starts.
  double get zoom;

  /// Around the middle of the stage.
  void zoomBy(double factor);
  void reset();
}

/// The camera of a world.
final class WorldCamera extends ChangeNotifier implements StageCamera {
  WorldCamera(this.world) {
    world.addListener(_moved);
    _zoom = zoom;
  }

  final WorldController world;
  late double _zoom;

  void _moved() {
    if (zoom == _zoom) return;
    _zoom = zoom;
    notifyListeners();
  }

  @override
  double get zoom => world.zoom;

  @override
  void zoomBy(double factor) => world.zoomBy(factor);

  @override
  void reset() => world.resetCamera();

  @override
  void dispose() {
    world.removeListener(_moved);
    super.dispose();
  }
}

/// A switch in the View menu of a stage: how it is looked at, never what the
/// document says.
final class ViewSwitch {
  const ViewSwitch(this.label, this.value, this.onChanged, {this.shortcut});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final WorkShortcut? shortcut;
}
