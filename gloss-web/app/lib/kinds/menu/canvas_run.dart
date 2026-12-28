import '../../logic/canvas_scene.dart';
import '../../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../../logic/mc_text.dart';
import '../../model/model.dart';
import '../../services/catalogs.dart';
import '../../session/editor_session.dart';
import '../../session/open_workspace.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';

/// The components of the open look as the canvas shows them now.
///
/// They are laid out again when the document, the sample or a picture changed,
/// and with every tick of the game while something of them moves.
final class CanvasRun extends ChangeNotifier {
  CanvasRun(this.session, this.workspace) {
    _heard = Together(<Listenable>[
      store,
      workspace.images,
      session.sample,
      session.host.pictures.ready,
    ])..addListener(notifyListeners);
    session.playback.addListener(_played);
  }

  final EditorSession session;
  final OpenWorkspace workspace;
  late final Listenable _heard;

  EditorStore get store => workspace.store;

  final McTextCache _texts = McTextCache();
  final ImageCharCache _characters = ImageCharCache();

  CanvasScene? _scene;
  Object? _madeFor;
  bool _moves = false;
  int _pictures = 0;

  /// Milliseconds of the clock of all stages. A tick is 50 of them.
  int get ms => session.playback.ms;

  GlossTextExpressionSamples get samples =>
      session.sample.texts(names: store.workspaceNames);

  CanvasScene get scene {
    final HuiCatalogs catalogs = store.catalogs;
    final Object wanted = (
      store.workspace.activeId,
      store.documentRevision,
      store.workspace.contentRevision,
      store.openLookId,
      (store.previewUiScale, store.trueRender, _faces),
      (workspace.images.revision, session.sample.revision),
      catalogs,
      _moves ? ms ~/ huiAnimationTick.inMilliseconds : 0,
    );
    final CanvasScene? kept = _scene;
    if (kept != null && wanted == _madeFor) return kept;
    if (workspace.images.revision != _pictures) {
      // A picture that was uploaded again keeps its name and has other pixels.
      _pictures = workspace.images.revision;
      _characters.clear();
    }
    final CanvasScene scene = buildCanvasScene(
      menu: store.menu,
      components: store.lookComponents,
      uiScale: store.previewUiScale,
      trueRender: store.trueRender,
      togglePreview: store.togglePreviewFor,
      textCache: _texts,
      images: workspace.images,
      catalogs: catalogs,
      charCache: _characters,
      animations: store.workspaceAnimations,
      emoji: store.workspaceEmoji,
      expressionSamples: samples,
      animationTicks: ms ~/ huiAnimationTick.inMilliseconds,
    );
    final bool moves = menuMoves(
      store.menu,
      store.lookComponents,
      scene,
      real: store.trueRender,
    );
    if (moves == _moves) {
      _madeFor = wanted;
    } else {
      // The tick belongs to what it was made for, from now on or no longer.
      _moves = moves;
      _madeFor = null;
    }
    return _scene = scene;
  }

  /// Which icon each toggle shows. The store has no revision for them.
  String get _faces => <String>[
    for (final MapEntry<String, bool> face in store.togglePreviewState.entries)
      if (!face.value) face.key,
  ].join('\n');

  /// Whether anything on the canvas changes by itself.
  bool get moves {
    scene;
    return _moves;
  }

  void _played() {
    if (_moves) notifyListeners();
  }

  @override
  void dispose() {
    _heard.removeListener(notifyListeners);
    session.playback.removeListener(_played);
    super.dispose();
  }
}

/// Whether [scene] changes with the time: a text or a picture that is
/// animated, scrambled letters, particles, and with [real] places also what a
/// condition or a motion does.
bool menuMoves(
  HuiMenu menu,
  List<HuiComponent> components,
  CanvasScene scene, {
  required bool real,
}) =>
    real &&
        (menu.extras['show'] is String ||
            components.any(
              (HuiComponent component) =>
                  component.extras['show'] is String ||
                  component.extras['motion'] != null,
            )) ||
    scene.items.any(
      (CanvasItem item) => item.isAnimated || _scrambles(item.text),
    ) ||
    scene.particleLayers.any(
      (GlossParticleLayer layer) =>
          layer.emission.pattern != 'steady' &&
          layer.emission.pattern != 'corners',
    );

bool _scrambles(McTextResult? text) =>
    text != null &&
    text.lines.any(
      (List<McSpan> line) => line.any((McSpan span) => span.obfuscated),
    );
