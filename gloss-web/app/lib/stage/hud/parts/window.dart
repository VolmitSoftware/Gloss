import '../hud_state.dart';

/// Something in front of the world that takes the pointer.
abstract interface class HudWindow implements HudPart {
  /// Whether nothing else of the screen is left behind it.
  bool get fillsScreen;

  /// Whether the world behind it is out of focus.
  bool get blurs;
}
