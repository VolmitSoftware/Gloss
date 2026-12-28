import '../../logic/preview_card_scene.dart';
import '../../logic/preview_sim.dart';
import '../../logic/preview_sim_controls.dart';
import '../../model/particle_layer.dart';
import '../../model/preview_doc.dart';
import '../../session/editor_session.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';

/// Gives the simulation the target and the variables of the open preview.
void syncCard(EditorStore store) {
  final HuiPreviewDoc? doc = store.previewDoc;
  if (doc == null) return;
  store.previewSim.sync(doc, store.previewRevision, store.catalogs.previewLang);
  store.previewSim.sim.names = store.workspaceNames;
}

/// The open card as the simulated target makes it, and what moves it: the
/// clock of all stages, one tick of the simulation for one tick of the game.
final class OpenCard extends ChangeNotifier {
  OpenCard(this.session, this.store) {
    _tick = session.playback.ms ~/ 50;
    syncCard(store);
    store.addListener(_changed);
    session.playback.everyTick.addListener(_ticked);
  }

  final EditorSession session;
  final EditorStore store;

  PreviewSim get sim => store.previewSim.sim;

  PreviewCardScene _scene = PreviewCardScene.empty;
  List<String> _failures = const <String>[];
  bool _stale = true;

  PreviewCardScene get scene {
    _build();
    return _scene;
  }

  /// What the elements could not work out, the first one first.
  List<String> get failures {
    _build();
    return _failures;
  }

  /// Whether the card changes by itself.
  bool get moves {
    final PreviewSimController controller = store.previewSim;
    return controller.autoAnimated ||
        controller.forcePlay ||
        (store.previewDoc?.particleLayers.any(
              (GlossParticleLayer layer) =>
                  layer.emission.pattern != 'steady' &&
                  layer.emission.pattern != 'corners',
            ) ??
            false);
  }

  void _build() {
    if (!_stale) return;
    _stale = false;
    final HuiPreviewDoc? doc = store.previewDoc;
    final List<String> failures = <String>[];
    _scene = doc == null
        ? PreviewCardScene.empty
        : buildCardScene(
            doc,
            sim,
            onError: failures.add,
            emoji: store.workspaceEmoji,
          );
    _failures = failures;
  }

  void _changed() {
    syncCard(store);
    _stale = true;
    notifyListeners();
  }

  int _tick = 0;

  void _ticked() {
    final int now = session.playback.ms ~/ 50;
    final int passed = now - _tick;
    _tick = now;
    if (!session.playback.playing || !moves || passed <= 0) return;
    // A page that slept, or that stood still, goes on where it was.
    store.previewSim.tick(passed > 20 ? 1 : passed);
  }

  @override
  void dispose() {
    store.removeListener(_changed);
    session.playback.everyTick.removeListener(_ticked);
    super.dispose();
  }
}
