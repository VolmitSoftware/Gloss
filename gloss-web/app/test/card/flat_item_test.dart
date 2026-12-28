/// The items on the flat card of Design, as the game shows them in a frame.
library;

import 'package:gloss_editor/kinds/container_preview/flat_item.dart';
import 'package:gloss_editor/mc/assets/mc_display_pose.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/pack_models.dart';
import '../support/recording_brush.dart';

void main() {
  Future<List<String>> drawn(String id) async {
    final WorldModels models = await packModels();
    final MemoryPictures pictures = MemoryPictures();
    for (final String address in models.index!.textures.values) {
      pictures.arrive(address, 1024, 1024);
    }
    final RecordingBrush brush = RecordingBrush();
    final bool isWhole = paintFlat(
      brush,
      pictures,
      models.item(id, pose: McDisplayPose.fixed),
      addressOf: (String name) => models.index!.textures[name] ?? name,
      x: 100,
      y: 50,
      size: 16,
    );
    expect(isWhole, isTrue);
    return brush.calls
        .where((String call) => call.startsWith(RegExp('image|translate')))
        .toList();
  }

  test('a block is one side of it at half the size', () async {
    final List<String> stone = await drawn('stone');
    expect(stone, hasLength(2));
    expect(stone.first, 'translate 100 50');
    expect(stone.last, startsWith('image -4 -4 8 8 '));
  });

  test('a flat item is its whole picture', () async {
    final List<String> diamond = await drawn('diamond');
    expect(diamond.first, 'translate 100 50');
    expect(diamond[1], startsWith('image -8 -8 16 16 '));
  });
}
