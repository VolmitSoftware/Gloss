import 'dart:math' as math;

import '../state/notifier.dart';

int _wallClock() => DateTime.now().millisecondsSinceEpoch;

/// Asks for [onFrame] before every frame of the screen until the answer is
/// called. The page gives it; a test calls it itself.
typedef FrameSource = void Function() Function(void Function() onFrame);

/// How long the server takes for one tick, in milliseconds.
const int millisecondsPerTick = 50;

const List<double> playSpeeds = <double>[.25, .5, 1, 2];

/// What a mark on the time line stands for.
enum PlayTone {
  event,
  wait,
  speech,

  /// What no player gets, because no tick of the server falls into it.
  unsent,
}

final class PlayMark {
  const PlayMark(this.tick, this.words, this.tone, {this.onMove, this.onDone});

  final double tick;
  final String words;
  final PlayTone tone;

  /// Hears of every whole tick that somebody drags it to, also of one behind
  /// the end. Null for a mark that stays.
  final void Function(double tick)? onMove;

  /// Ends that drag, and says whether it counts.
  final void Function(bool counts)? onDone;
}

/// The one clock of all stages: animations, obfuscated text, particles, and
/// what happens once from its start to its end.
///
/// Texts read [ms], the clock of the server, because Gloss reads its frames
/// from the time of day. What happens once follows from [tick] and [seed]
/// alone, so any moment can be shown again: [ms] goes back together with
/// [tick].
///
/// Frames only come while it plays and some stage moves, so a still stage
/// costs nothing.
///
/// ```dart
/// playback.begin(length: 60, rolls: true);   // the stage opens
/// playback..begin(length: 60)..play();       // a press lets it happen
/// playback.refit(length: 80);                // an edit made it longer
/// ```
final class Playback extends ChangeNotifier {
  Playback({bool stands = false, int Function()? clock})
    : _clock = clock ?? _wallClock,
      _stands = stands,
      _playing = !stands {
    _start = _clock();
    _zero = _start;
  }

  /// A longer pause between two frames means that the page was out of sight.
  static const int _awayMilliseconds = 1000;

  final int Function() _clock;
  bool _playing, _stands;

  /// Whether a person chose between playing and standing, and whether the end
  /// stopped it.
  bool _chosen = false, _ended = false;

  /// The time of the server at the start of the run, and the milliseconds of
  /// it that had passed when the clock on the wall said [_start].
  late int _zero;
  double _passed = 0;
  late int _start;

  double? _length;
  bool _loops = false, _rolls = false;
  List<PlayMark> _marks = const <PlayMark>[];
  double _speed = 1;
  int _seed = 1;

  bool get playing => _playing;

  /// The run in ticks; null for what has no end.
  double? get length => _length;

  /// Begins again after the end. A loop keeps the step of the server: it
  /// starts at every full round of the clock, as the clips of Gloss do.
  bool get loops => _loops;
  List<PlayMark> get marks => _marks;

  /// Whether something in the run is random, so that another seed shows
  /// another one.
  bool get rolls => _rolls;
  int get seed => _seed;

  double get _elapsed =>
      _playing ? _passed + (_clock() - _start) * _speed : _passed;

  double get _lengthMs => _length! * millisecondsPerTick;

  /// Milliseconds of the day the stages show, and the game ticks in them.
  int get ms => _zero + _elapsed.floor();
  double get ticks => ms / millisecondsPerTick;

  /// Ticks since the start of the run, at most [length].
  double get tick {
    final double elapsed = _elapsed;
    if (_length == null) return elapsed / millisecondsPerTick;
    if (_length! <= 0) return 0;
    if (!_loops) return math.min(elapsed / millisecondsPerTick, _length!);
    return (_zero % _lengthMs + elapsed) % _lengthMs / millisecondsPerTick;
  }

  double get speed => _speed;
  set speed(double next) {
    if (next == _speed) return;
    _rebase();
    _speed = next;
    _tell();
  }

  /// Tells once per game tick, for texts that are widgets.
  Listenable get everyTick => _everyTick;
  final ChangeNotifier _everyTick = ChangeNotifier();
  int _toldTick = 0;

  /// Whether the person wants less motion. It then stands until Play is
  /// pressed.
  set stands(bool value) {
    if (value == _stands) return;
    _stands = value;
    if (!_chosen) _set(!value);
  }

  /// A new run starts now. It plays unless somebody let the clock stand.
  void begin({
    double? length,
    bool loops = false,
    bool rolls = false,
    List<PlayMark> marks = const <PlayMark>[],
  }) {
    _zero = ms;
    _passed = 0;
    _start = _clock();
    _fit(length, loops, rolls, marks);
    if (_ended) {
      _ended = false;
      _playing = true;
    }
    _follow();
    _tell();
  }

  /// Takes the run after an edit; the playhead stays where it is.
  void refit({
    double? length,
    bool loops = false,
    bool rolls = false,
    List<PlayMark> marks = const <PlayMark>[],
  }) {
    _rebase();
    _fit(length, loops, rolls, marks);
    if (length != null && !loops) _passed = math.min(_passed, _lengthMs);
    _tell();
  }

  void _fit(double? length, bool loops, bool rolls, List<PlayMark> marks) {
    _length = length;
    _loops = loops;
    _rolls = rolls;
    _marks = marks;
  }

  void toggle() => _playing ? pause() : play();

  /// At its end it begins anew.
  void play() {
    _chosen = true;
    if (_playing) return;
    if (_length != null && !_loops && _passed >= _lengthMs) _passed = 0;
    _set(true);
  }

  void pause() {
    _chosen = true;
    _ended = false;
    _set(false);
  }

  /// Holds at [tick] of the run.
  void seek(double tick) {
    _chosen = true;
    _ended = false;
    _hold();
    final double to = math.max(
      0,
      math.min(tick, _length ?? double.infinity) * millisecondsPerTick,
    );
    _passed = _loops && _lengthMs > 0 ? _roundStart() + to : to;
    _follow();
    _tell();
  }

  /// Plays from the start with the same seed.
  void again() {
    _chosen = true;
    _hold();
    _passed = _loops && _lengthMs > 0 ? _roundStart() : 0;
    _set(true);
  }

  /// Plays from the start with another seed.
  void roll() {
    _seed++;
    again();
  }

  /// One tick further while it stands.
  void step([int ticks = 1]) => showAt(ms + millisecondsPerTick * ticks);

  /// Holds at [time] of the server.
  void showAt(int time) {
    final bool played = _playing;
    if (played) {
      _chosen = true;
      _hold();
    }
    if (time == ms && !played) return;
    _ended = false;
    _passed = (time - _zero).toDouble();
    _follow();
    _tell();
  }

  /// Where the present round of a loop starts, from [_zero].
  double _roundStart() {
    final double at = _zero % _lengthMs + _passed;
    return _passed - at % _lengthMs;
  }

  void _rebase() {
    _passed = _elapsed;
    _start = _clock();
  }

  void _hold() {
    _passed = _elapsed;
    _playing = false;
  }

  void _set(bool playing) {
    if (playing == _playing) return;
    if (playing) {
      _start = _clock();
      _playing = true;
      _ended = false;
    } else {
      _hold();
    }
    _follow();
    _tell();
  }

  // --- frames -----------------------------------------------------------------

  final Set<Object> _movers = <Object>{};
  FrameSource? _source;
  void Function()? _stop;
  int? _lastFrame;

  /// [owner] is a stage that shows something that moves, or stopped to.
  void moves(Object owner, bool moving) {
    final bool changed = moving ? _movers.add(owner) : _movers.remove(owner);
    if (changed) _follow();
  }

  FrameSource? get frames => _source;
  set frames(FrameSource? source) {
    _stop?.call();
    _stop = null;
    _source = source;
    _follow();
  }

  void _follow() {
    final bool wanted = _playing && _movers.isNotEmpty;
    if (wanted == (_stop != null)) return;
    if (wanted) {
      _lastFrame = null;
      _stop = _source?.call(_frame);
    } else {
      _stop?.call();
      _stop = null;
    }
  }

  void _frame() {
    final int now = _clock();
    final int since = now - (_lastFrame ?? now);
    _lastFrame = now;
    if (_length != null && !_loops) {
      // Nobody saw what happened meanwhile, so it waits.
      if (since > _awayMilliseconds) _start += since;
      if (_elapsed >= _lengthMs) {
        _passed = _lengthMs;
        _playing = false;
        _ended = true;
        _follow();
      }
    }
    _tell();
  }

  void _tell() {
    notifyListeners();
    final int tick = ms ~/ millisecondsPerTick;
    if (tick == _toldTick) return;
    _toldTick = tick;
    _everyTick.notifyListeners();
  }

  @override
  void dispose() {
    _stop?.call();
    _stop = null;
    _everyTick.dispose();
    super.dispose();
  }
}
