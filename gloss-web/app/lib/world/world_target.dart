import '../state/document_reading.dart';
import 'world_items.dart' show LyingItem;
import 'world_wall.dart' show BlockCell;

/// What a press in the meadow meets.
sealed class WorldTarget {
  const WorldTarget();
}

/// Something that a document put there.
final class DocumentTarget extends WorldTarget {
  const DocumentTarget(this.reading);

  final DocumentReading reading;
}

/// An animal, a monster or another player.
final class CreatureTarget extends WorldTarget {
  const CreatureTarget(this.key);

  final String key;
}

final class ItemTarget extends WorldTarget {
  const ItemTarget(this.item);

  final LyingItem item;
}

final class BlockTarget extends WorldTarget {
  const BlockTarget(this.cell);

  final BlockCell cell;
}
