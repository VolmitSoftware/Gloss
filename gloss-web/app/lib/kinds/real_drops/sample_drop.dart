import 'dart:math' as math;

import '../../config/showcase_flavor.dart';
import '../../logic/canvas_scene.dart' show huiIsBlockLikeMaterial;
import '../../logic/real_drop_labels.dart';
import '../../logic/real_drop_stage.dart';
import '../../model/gloss_real_drops.dart';
import '../../model/json_codec.dart' show HuiFormatException;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/sample.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'real_drops_spec.dart';

const WorkspaceDocKind _kind = WorkspaceDocKind.realDrops;

/// What the stage throws one after the other: every way that a drop can look.
const List<ShowcaseDrop> stageDrops = <ShowcaseDrop>[
  ...showcaseDrops,
  ShowcaseDrop(
    material: 'bundle',
    displayName: '',
    amount: 1,
    block: false,
    maxStackSize: 1,
    contents: <DropContent>[
      ('cobblestone', 40),
      ('torch', 12),
      ('cookie', 6),
      ('arrow', 4),
      ('feather', 2),
    ],
  ),
];

/// An item without its namespace.
String dropMaterialOf(String item) {
  final String name = item.trim().toLowerCase();
  return name.substring(name.indexOf(':') + 1);
}

/// The stack of the sample. Without an item the stage takes some in turn, and
/// [number] says which turn it is.
ShowcaseDrop sampleDrop(Sample sample, [int number = 0]) {
  final String wanted = dropMaterialOf(
    sample.extra<String>(_kind, RealDropsSpec.item),
  );
  final String material = wanted.isEmpty
      ? dropStageRotation[number % dropStageRotation.length]
      : wanted;
  ShowcaseDrop? known;
  for (final ShowcaseDrop drop in stageDrops) {
    if (drop.material == material) known = drop;
  }
  final int most = known?.maxStackSize ?? 64;
  return ShowcaseDrop(
    material: material,
    displayName: sample.extra<String>(_kind, RealDropsSpec.customName),
    amount: math.min(
      most,
      sample.extra<double>(_kind, RealDropsSpec.amount).round(),
    ),
    block: known?.block ?? huiIsBlockLikeMaterial(material),
    maxStackSize: most,
    contents: known?.contents ?? const <DropContent>[],
  );
}

/// `{count}` and `{type}` of a label for the stack of the sample.
Map<String, String> dropLabelTokens(PropertyContext part) {
  final ShowcaseDrop drop = sampleDrop(part.session.sample);
  return <String, String>{
    '{count}': '${drop.amount}',
    '{type}': glossDropTypeName(
      _labelsOf(part),
      drop.registryName,
      displayName: drop.displayName,
      names: part.workspace.store.workspaceNames,
    ),
  };
}

/// The labels of the open look, or those of Default while it has none.
GlossRealDropLabels _labelsOf(PropertyContext part) {
  try {
    if (part.value(const JsonPath('labels')) case final Object labels) {
      return GlossRealDropLabels.fromJson(labels);
    }
  } on HuiFormatException {
    // The row of the wrong value says so.
  }
  return part.workspace.store.realDropSettingsDoc?.presentation.labels ??
      GlossRealDropLabels();
}
