import '../playback.dart';

/// The run of one stage on the clock that all stages share. The next stage
/// finds the clock without it.
final class StageRun {
  StageRun(this.clock);

  final Playback clock;

  /// Its marks tell this run from the one of another stage.
  List<PlayMark> _marks = const <PlayMark>[];

  void begin({
    double? length,
    bool loops = false,
    List<PlayMark> marks = const <PlayMark>[],
  }) {
    _marks = List<PlayMark>.unmodifiable(marks);
    clock.begin(length: length, loops: loops, marks: _marks);
  }

  void refit({
    double? length,
    bool loops = false,
    List<PlayMark> marks = const <PlayMark>[],
  }) {
    _marks = List<PlayMark>.unmodifiable(marks);
    clock.refit(length: length, loops: loops, marks: _marks);
  }

  /// The stage closes.
  void end() {
    if (clock.length != null && identical(clock.marks, _marks)) clock.begin();
  }
}
