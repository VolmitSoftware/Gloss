import 'dart:convert';

import 'package:gloss_editor/kinds/flow_map/flow_board.dart';
import 'package:gloss_editor/logic/world/panel_place.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_panel.dart';

import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import 'containers_screen.dart';

const String flowMap = 'Flow map';
const String flowWorld = '11111111-2222-4333-8444-555555555555';
const String flowPlayer = '069a79f4-44e9-4726-a5be-fca90e38aaf5';

Map<String, Object?> flowMenu(
  Map<String, Map<String, Object?>> routes,
) => <String, Object?>{
  'offset': <double>[0, 1.7, 2.5],
  'components': <Object?>[
    for (final MapEntry<String, Map<String, Object?>> route in routes.entries)
      <String, Object?>{
        'id': route.key,
        'offset': <double>[0, 0, 0],
        'data': <String, Object?>{
          'type': 'button',
          'icon': <String, Object?>{'type': 'text', 'text': route.key},
          'actions': <Object?>[
            <String, Object?>{'type': 'navigate', ...route.value},
          ],
        },
      },
  ],
};

Map<String, Object?> leadsTo(String menu) => <String, Object?>{
  'mode': 'push',
  'target': menu,
};

/// Hub leads to Shop and Warps, Shop back and to a menu that is gone, and
/// Secret stands alone in a folder.
Future<ScreenDriver> openFlow({
  bool inFolder = false,
  bool menus = true,
  Map<String, Object?>? board,
  bool draws = true,
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
}) async {
  final MemoryHost host = MemoryHost();
  host.pagePictures.draws = draws;
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  final WorkspaceFolder folder = workspace.createFolder(title: 'Events');
  void menu(
    String title,
    Map<String, Map<String, Object?>> routes, [
    String? folderId,
  ]) => workspace.create(
    title: title,
    runtimeId: title.toLowerCase(),
    json: jsonEncode(flowMenu(routes)),
    folderId: folderId,
  );
  if (menus) {
    menu('Hub', <String, Map<String, Object?>>{
      'shop-open': leadsTo('shop'),
      'warps-open': leadsTo('warps'),
    });
    menu('Shop', <String, Map<String, Object?>>{
      'back': <String, Object?>{'mode': 'back'},
      'sale': leadsTo('sale'),
    });
    menu('Warps', <String, Map<String, Object?>>{'hub': leadsTo('hub')});
    menu('Secret', <String, Map<String, Object?>>{}, folder.id);
  }
  workspace.create(
    title: 'Routes of the server',
    kind: WorkspaceDocKind.panel,
    json: encodeWorkspacePanel(
      WorkspacePanelData(
        scopeFolderId: inFolder ? folder.id : null,
        runtimeBoardId: board?['id'] as String?,
        runtimeBoard: board,
      ),
    ),
  );
  await workspace.writesSettled;
  workspace.dispose();
  final ScreenDriver screen = await ScreenDriver.open(
    host: host,
    width: width,
    touch: width < 500,
    mode: mode,
  );
  await screen.settle();
  return screen;
}

Map<String, Object?> flowPanel() => <String, Object?>{
  'schemaVersion': 1,
  'id': 'spawn',
  'uuid': '22222222-2222-4222-8222-222222222222',
  'revision': 4,
  'rootMenuId': 'hub',
  'transform': <String, Object?>{
    'worldKey': 'minecraft:overworld',
    'worldUuid': flowWorld,
    'x': 10,
    'y': 70,
    'z': -4,
    'yaw': 90,
    'pitch': 0,
    'roll': 0,
    'scale': 1,
  },
  'follow': <String, Object?>{
    'mode': 'none',
    'targetPlayerUuid': null,
    'rotation': 'fixed',
  },
  'visibility': <String, Object?>{
    'mode': 'public',
    'viewPermission': null,
    'interactPermission': null,
    'viewRange': panelViewRange,
    'interactionRange': panelPressRange,
  },
  'show': true,
};

extension FlowScreen on ScreenDriver {
  FlowBoard get board => FlowMap.of(store);

  FlowNode node(String title) =>
      board.nodes.firstWhere((FlowNode node) => node.title == title);

  WorkspacePanelPoint? place(String title) =>
      store.panelDoc!.positions[node(title).id];

  /// Of the board in a picture of this size, where it is centred.
  double scaleOf(double width, double height) {
    final FlowBox box = board.bounds!;
    return <double>[
      1,
      (width - 80) / (box.right - box.left),
      (height - 80) / (box.bottom - box.top),
    ].reduce((double a, double b) => a < b ? a : b);
  }

  /// Where the middle of the head of a menu is drawn.
  ({double x, double y}) head(String title) {
    final FlowBox box = board.bounds!;
    final double scale = scaleOf(800, 600);
    final FlowNode at = node(title);
    return (
      x:
          (800 - (box.right - box.left) * scale) / 2 +
          (at.x - box.left + 100) * scale,
      y:
          (600 - (box.bottom - box.top) * scale) / 2 +
          (at.y - box.top + 20) * scale,
    );
  }

  Object? panel(String path) => file('runtimeBoard.$path');

  Future<void> openPanel() async {
    await openPart(const PartRef('world', 'panel'));
    await press('Properties');
  }
}
