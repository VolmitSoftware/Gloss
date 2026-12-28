import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../host/editor_host.dart';
import '../../host/page_pictures.dart';
import '../../logic/canvas_scene.dart';
import '../../logic/viewport_math.dart' show WorldBounds;
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../property/property_context.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_models.dart';
import '../../stage/world_pack.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart';
import '../menu/menu_things.dart';
import 'flow_board.dart';

/// Where the picture of a menu lies on a sheet of them.
typedef MenuStill = ({String sheet, double x, double y});

/// A small picture of every menu on a flow map, straight from the front.
///
/// The world that draws them is there only for that moment. A menu is drawn
/// again when its file says something else.
final class MenuStills extends ChangeNotifier {
  MenuStills._(this._store, this._host);

  static final Expando<MenuStills> _kept = Expando<MenuStills>();

  static MenuStills of(PropertyContext part) => _kept[part.workspace.store] ??=
      MenuStills._(part.workspace.store, part.session.host);

  final EditorStore _store;
  final EditorHost _host;

  /// In pixels of a sheet, which has two for one of the board.
  static const double width = FlowNode.width * 2;
  static const double height = FlowNode.stillHeight * 2;

  /// A sheet is as large as one picture of the page can be.
  static const int _across = 4, _down = 7;

  /// Null for a menu that cannot be drawn.
  final Map<Object, MenuStill?> _drawn = <Object, MenuStill?>{};

  /// By the name of the document. Asking for one reads no file.
  Map<String, MenuStill?> _shown = const <String, MenuStill?>{};
  List<WorkspaceDoc> _menus = const <WorkspaceDoc>[];
  List<WorkspaceDoc> _wanted = const <WorkspaceDoc>[];
  late PropertyContext _part;
  bool _draws = false;

  Object _keyOf(WorkspaceDoc doc) =>
      (doc.json, _part.workspace.images.revision);

  MenuStill? operator [](String id) => _shown[id];

  void _show() => _shown = <String, MenuStill?>{
    for (final WorkspaceDoc doc in _menus) doc.id: _drawn[_keyOf(doc)],
  };

  /// Draws those of [menus] that it does not have, and forgets all others.
  void want(PropertyContext part, List<WorkspaceDoc> menus) {
    _part = part;
    _menus = menus;
    final Map<Object, WorkspaceDoc> all = <Object, WorkspaceDoc>{
      for (final WorkspaceDoc doc in menus) _keyOf(doc): doc,
    };
    _drawn.removeWhere((Object key, MenuStill? _) => !all.containsKey(key));
    _wanted = <WorkspaceDoc>[
      for (final MapEntry<Object, WorkspaceDoc> each in all.entries)
        if (!_drawn.containsKey(each.key)) each.value,
    ];
    _show();
    if (_wanted.isEmpty || _draws) return;
    _draws = true;
    unawaited(_draw());
  }

  Future<void> _draw() async {
    try {
      await _host.world.load();
      while (_wanted.isNotEmpty && _host.world.state == WorldPackState.ready) {
        final List<WorkspaceDoc> now = _wanted.take(_across * _down).toList();
        _wanted = _wanted.sublist(now.length);
        await _sheet(<Object, HuiMenu?>{
          for (final WorkspaceDoc doc in now) _keyOf(doc): _read(doc.json),
        });
        _show();
        notifyListeners();
      }
    } finally {
      _draws = false;
    }
  }

  static HuiMenu? _read(String json) {
    try {
      return HuiMenu.fromJson(jsonDecode(json) as Map<String, Object?>);
    } on Object {
      return null;
    }
  }

  Future<void> _sheet(Map<Object, HuiMenu?> menus) async {
    final int across = math.min(_across, menus.length);
    final int down = (menus.length / across).ceil();
    LayerBox place(int index) => (
      left: index % across * width,
      top: index ~/ across * height,
      width: width,
      height: height,
    );
    final PagePicture? picture = await _host.pagePictures.stage(
      () => StageLayers(width * across, height * down, <StageLayer>[
        for (final (int index, HuiMenu? menu) in menus.values.indexed)
          _layer(menu, place(index)),
      ], background: 'transparent'),
    );
    final String sheet = picture == null
        ? ''
        : 'data:image/png;base64,${base64Encode(picture.png)}';
    for (final (int index, Object key) in menus.keys.indexed) {
      final LayerBox box = place(index);
      _drawn[key] = picture == null || menus[key] == null
          ? null
          : (sheet: sheet, x: box.left, y: box.top);
    }
  }

  // --- one menu -------------------------------------------------------------------

  /// How much of the picture stays free around a menu, and the smallest height
  /// that it shows, in blocks.
  static const double _air = 1.16, _least = 1;

  WorldLayer _layer(HuiMenu? menu, LayerBox box) {
    final WorldModels models = _host.world.models;
    final Stage stage = Stage(font: models.font, particles: models.particles);
    if (menu == null) return WorldLayer(box, stage, _eyeOn(null), 0);
    final CanvasScene scene = buildCanvasScene(
      menu: menu,
      uiScale: 1,
      trueRender: false,
      togglePreview: (String _) => true,
      textCache: McTextCache(),
      images: _part.workspace.images,
      catalogs: _store.catalogs,
      animations: _store.workspaceAnimations,
      emoji: _store.workspaceEmoji,
      expressionSamples: _part.session.sample.texts(
        names: _store.workspaceNames,
      ),
    );
    final Eye eye = _eyeOn(scene.iconBounds);
    final StageSituation now = StageSituation(
      _part,
      ms: 0,
      tick: 0,
      eye: eye,
      models: models,
      memory: StageMemory(),
    );
    final MenuPlace place = MenuPlace.of(menu.offset, Vector3.zero);
    for (final MenuPart part in menuParts(scene, place)) {
      partThings(
        'menu/${part.id}',
        part,
        now,
        images: _part.workspace.images,
        pressable: false,
      ).forEach(stage.put);
    }
    return WorldLayer(box, stage, eye, 0);
  }

  /// Looks north, where a menu hangs, from far enough to cut nothing off.
  static Eye _eyeOn(WorldBounds? bounds) => Eye.flat(
    Vector3(bounds?.centerX ?? 0, bounds?.centerY ?? 0, 32),
    tall: bounds == null
        ? _least
        : math.max(
            _least,
            _air * math.max(bounds.height, bounds.width * height / width),
          ),
    yaw: 180,
  );
}
