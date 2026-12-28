import 'package:block_stage/block_stage.dart' show Eye, Vector3;

import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/document_reading.dart';
import '../state/notifier.dart';
import 'world_play.dart';

/// The one meadow of a session, for everything on the page that shows it. The
/// player comes back to the place that he left.
///
/// ```dart
/// WorldVisit.of(session).enter(open);   // The page of the World is there.
/// WorldVisit.of(session).play?.rows;    // The list beside it.
/// ```
final class WorldVisit extends ChangeNotifier {
  WorldVisit._(this._session);

  factory WorldVisit.of(EditorSession session) =>
      _all[session] ??= WorldVisit._(session);

  static final Expando<WorldVisit> _all = Expando<WorldVisit>();

  final EditorSession _session;

  /// Null while the World is closed.
  WorldPlay? get play => _play;
  WorldPlay? _play;

  final Map<String, _Left> _left = <String, _Left>{};

  /// Makes the meadow of [open]. It begins once the page calls [arrive].
  WorldPlay enter(OpenWorkspace open) {
    leave();
    final WorldPlay play = _play = WorldPlay(
      _session,
      open,
      onNamed: (DocumentReading it) => _session.pickInWorld(it.id),
      onOpened: (DocumentReading it) => _session.documents.open(it.id),
    );
    return play;
  }

  void arrive() {
    final WorldPlay? play = _play;
    if (play == null) return;
    final _Left? left = _left[play.run.workspace.workspace.id];
    if (left == null || left.world != _session.sample.world) {
      play.begin();
    } else {
      play.begin(
        returns: true,
        arrives: () => play.run.walk.stand(
          play.run.places.toMeadow(left.at),
          yaw: left.yaw,
          pitch: left.pitch,
        ),
      );
    }
    notifyListeners();
  }

  void leave() {
    final WorldPlay? play = _play;
    if (play == null) return;
    _play = null;
    if (play.isBegun) {
      final Eye eye = play.run.walk.eye;
      _left[play.run.workspace.workspace.id] = _Left(
        _session.sample.world,
        play.run.places.toServer(play.run.walk.feet),
        eye.yaw,
        eye.pitch,
      );
    }
    play.dispose();
  }
}

/// Where the player stood, in blocks of the server.
final class _Left {
  const _Left(this.world, this.at, this.yaw, this.pitch);

  final String world;
  final Vector3 at;
  final double yaw, pitch;
}
