/// Where a panel and the card of a container hang.
library;

import 'package:block_stage/block_stage.dart' show Vector3;
import 'package:gloss_editor/logic/world/card_pose.dart';
import 'package:gloss_editor/logic/world/panel_place.dart';
import 'package:gloss_editor/mc/scene/mc_math.dart';
import 'package:gloss_editor/model/runtime_panel_definition.dart';
import 'package:gloss_editor/preview/menu_place.dart';
import 'package:test/test.dart';

import 'cases.dart';

McVec3 _point(Object? value) {
  final List<double> parts = numbers(value);
  return McVec3(parts[0], parts[1], parts[2]);
}

List<double> _parts(Vector3 at) => <double>[at.x, at.y, at.z];

RuntimePanelTransform _transform(Object? value) {
  final List<double> parts = numbers(value);
  return RuntimePanelTransform(
    worldKey: 'minecraft:overworld',
    worldUuid: '',
    x: parts[0],
    y: parts[1],
    z: parts[2],
    yaw: parts[3],
    pitch: parts[4],
    roll: parts[5],
    scale: parts[6],
  );
}

void main() {
  vectors('panel-transform', (VectorCase row) {
    final RuntimePanelTransform panel = _transform(row['transform']);
    final double scale = panel.scale * number(row['uiScale']);
    final List<double> offset = numbers(row['offset']);
    final MenuPlace menu = MenuPlace(
      Vector3(panel.x, panel.y, panel.z),
      offset: Vector3(offset[0], offset[1], offset[2]),
      yaw: panel.yaw,
      pitch: panel.pitch,
      roll: panel.roll,
      scale: scale,
    );
    expect(scale, near(row['scale']));
    expect(_parts(menu.origin), nearAll(row['origin']));
    expect(
      _parts(menu.origin + menu.turned(scale, 0, 0)),
      nearAll(row['place']),
    );
  });

  vectors('panel-follow', (VectorCase row) {
    final List<double> target = numbers(row['target']);
    final RuntimePanelTransform placed = followedPanel(
      _transform(row['transform']),
      RuntimePanelFollow(
        mode: row['rotation'] == null
            ? RuntimePanelFollowMode.none
            : RuntimePanelFollowMode.player,
        targetPlayerUuid: null,
        rotation: switch (row['rotation']) {
          'YAW' => RuntimePanelFollowRotation.yaw,
          'FULL' => RuntimePanelFollowRotation.full,
          _ => RuntimePanelFollowRotation.fixed,
        },
      ),
      feet: McVec3(target[0], target[1], target[2]),
      yaw: target[3],
      pitch: target[4],
    );
    expect(<double>[
      placed.x,
      placed.y,
      placed.z,
      placed.yaw,
      placed.pitch,
      placed.roll,
      placed.scale,
    ], nearAll(row['placed']));
  });

  vectors('panel-reach', (VectorCase row) {
    if (row['viewRange'] != null) {
      expect(panelViewRange, row['viewRange']);
      expect(panelPressRange, row['interactionRange']);
      return;
    }
    final double distance = number(row['distance']);
    expect(panelWithin(distance, panelViewRange), row['seen']);
    expect(panelWithin(distance, panelPressRange), row['pressed']);
  });

  CardPose pose(
    Object? value,
    McVec3 target, [
    double scale = 1,
    double viewer = 1,
  ]) {
    final List<double> eye = numbers(value);
    return CardPose(
      McVec3(eye[0], eye[1], eye[2]),
      yaw: eye[3],
      pitch: eye[4],
      target: target,
      documentScale: scale,
      viewerScale: viewer,
    );
  }

  vectors('card-pose', (VectorCase row) {
    final CardPose card = pose(
      row['eye'],
      _point(row['target']),
      number(row['documentScale']),
      number(row['viewerScale']),
    );
    expect(card.anchor.toList(), nearAll(row['anchor']));
    expect(card.right.toList(), nearAll(row['right']));
    expect(card.up.toList(), nearAll(row['up']));
    expect(card.scale, near(row['scale']));
    expect(CardPose.pixel * card.scale, near(row['pixel']));
    expect(card.at(12, -7, 3).toList(), nearAll(row['at']));
    expect(card.at(-4, 2, 40).toList(), nearAll(row['deep']));
    expect(card.yaw - 180, near(row['yaw']));
    expect(-card.pitch, near(row['pitch']));
  });

  vectors('card-moved', (VectorCase row) {
    const McVec3 target = McVec3(0, 65, 4);
    expect(
      pose(row['eye'], target).movedFrom(pose(row['placed'], target)),
      row['moved'],
    );
  });
}
