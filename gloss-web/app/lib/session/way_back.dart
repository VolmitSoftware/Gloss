/// The way back from a field that was opened for a single change.
final class WayBack {
  void Function()? _back;

  void open(void Function() back) => _back = back;

  /// Goes back once. False when nobody came from anywhere.
  bool go() {
    final void Function()? back = _back;
    _back = null;
    back?.call();
    return back != null;
  }

  void forget() => _back = null;
}
