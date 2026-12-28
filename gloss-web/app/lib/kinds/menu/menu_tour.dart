import '../../session/editor_session.dart';
import '../../state/editor_store.dart';

/// A component that somebody wants to see pressed: its menu opens in Play, the
/// player looks at it and presses it by himself.
final class MenuTour {
  const MenuTour(this.component, {this.second = false, this.shift = false});

  /// The press that a trigger of an action waits for.
  factory MenuTour.on(String component, Set<String> triggers) {
    final String press = triggers.contains('left_click') || triggers.isEmpty
        ? 'left_click'
        : triggers.first;
    return MenuTour(
      component,
      second: press.contains('right'),
      shift: press.contains('shift'),
    );
  }

  final String component;
  final bool second, shift;

  static final Expando<MenuTour> _next = Expando<MenuTour>();

  void begin(EditorSession session, String menu) {
    final EditorStore? store = session.open?.store;
    if (store == null) return;
    _next[store] = this;
    session
      ..documents.open(menu)
      ..showView(EditorView.preview)
      ..playback.play();
  }

  /// The one that was asked for last. It is told once.
  static MenuTour? take(EditorStore store) {
    final MenuTour? tour = _next[store];
    _next[store] = null;
    return tour;
  }
}
