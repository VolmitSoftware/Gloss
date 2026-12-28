/// The `display` transform a stage asks a model for.
library;

import 'package:gloss_editor/mc/assets/mc_display_pose.dart';
import 'package:gloss_editor/mc/assets/mc_model_json.dart';
import 'package:gloss_editor/mc/assets/mc_model_resolver.dart';
import 'package:test/test.dart';

McResolvedModel _model(Map<String, McDisplayTransformJson> display) =>
    McResolvedModel(
      id: 'item/test',
      elements: const <McResolvedElement>[],
      textures: const <String, String>{},
      display: display,
      generated: true,
      entityBuiltin: false,
      layers: const <String>['item/test'],
    );

void main() {
  test('pose keys match the model JSON', () {
    expect(McDisplayPose.fixed.key, 'fixed');
    expect(McDisplayPose.thirdPersonRightHand.key, 'thirdperson_righthand');
    expect(McDisplayPose.firstPersonLeftHand.key, 'firstperson_lefthand');
  });

  test('none never reads the model, fixed reads its entry', () {
    final McResolvedModel model = _model(<String, McDisplayTransformJson>{
      'fixed': const McDisplayTransformJson(rotation: <double>[0, 180, 0]),
    });
    expect(mcDisplayTransform(model, McDisplayPose.none), isNull);
    expect(mcDisplayTransform(model, McDisplayPose.fixed)!.rotation, <double>[
      0,
      180,
      0,
    ]);
    expect(mcDisplayTransform(model, McDisplayPose.gui), isNull);
  });

  test('a left hand falls back to the right hand entry like the client', () {
    final McResolvedModel model = _model(<String, McDisplayTransformJson>{
      'thirdperson_righthand': const McDisplayTransformJson(
        scale: <double>[0.5, 0.5, 0.5],
      ),
    });
    expect(
      mcDisplayTransform(model, McDisplayPose.thirdPersonLeftHand)!.scale,
      <double>[0.5, 0.5, 0.5],
    );
  });
}
