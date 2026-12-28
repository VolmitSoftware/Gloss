import 'package:arcane_ui/arcane_ui.dart';

import '../../services/catalogs.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../stage/sprite_view.dart';
import '../../state/notifier.dart';
import '../container_preview/card_painter.dart' show itemInitials;

/// An icon as the item of a slot.
final class ShownItem {
  const ShownItem(
    this.material, {
    this.name,
    this.lore = const <String>[],
    this.count = 1,
    this.standsFor,
  });

  /// `minecraft:stone`, or the id of another plugin.
  final String material;

  /// With colours and tokens. Null when the item keeps its own name.
  final String? name;
  final List<String> lore;
  final int count;

  /// The type of an icon that has no form as an item.
  final String? standsFor;

  /// Null where there is no icon at all.
  static ShownItem? of(Object? icon) {
    if (icon is! Map<String, Object?>) return null;
    String text(String key) => switch (icon[key]) {
      final String text => text,
      _ => '',
    };
    ShownItem item(String material, {int count = 1}) => ShownItem(
      material,
      name: switch (icon['name']) {
        final String name => name,
        _ => null,
      },
      lore: <String>[
        if (icon['lore'] case final List<Object?> lore)
          for (final Object? line in lore) '${line ?? ''}',
      ],
      count: count < 1 ? 1 : count,
    );
    final String type = text('type');
    return switch (type) {
      'item' || 'customItem' when text('item').isNotEmpty => item(
        text('item'),
        count: switch (icon['count']) {
          final num count => count.toInt(),
          _ => 1,
        },
      ),
      'block' when text('block').isNotEmpty => item(text('block')),
      'playerHead' => item('minecraft:player_head'),
      'text' => ShownItem(_paper, name: text('text')),
      // Pictures and mobs have no form as an item, so the game shows paper.
      _ => ShownItem(_paper, standsFor: type),
    };
  }

  static const String _paper = 'minecraft:paper';

  /// "Gray Stained Glass Pane", as the game calls it.
  String get ownName => <String>[
    for (final String word in material.split(':').last.split('_'))
      if (word.isNotEmpty)
        const <String>{'of', 'on', 'a', 'the', 'and', 'with'}.contains(word)
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
  ].join(' ');

  /// "Gray stained glass pane" for `minecraft:gray_stained_glass_pane`.
  String get plainName {
    final String words = material.split(':').last.replaceAll('_', ' ').trim();
    return words.isEmpty
        ? material
        : '${words[0].toUpperCase()}${words.substring(1)}';
  }

  String? texture(HuiCatalogs catalogs) =>
      catalogs.textureFor(material) ??
      (material.startsWith('minecraft:')
          ? catalogs.textureFor(material.substring('minecraft:'.length))
          : null);
}

/// The picture of an item, or its initials while there is none.
class ItemPicture extends StatelessWidget {
  const ItemPicture(
    this.item, {
    required this.session,
    this.size = 16,
    super.key,
  });

  final ShownItem item;
  final EditorSession session;
  final double size;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    justify: BoxAlign.center,
    shrink: 0,
    overflowX: BoxOverflow.hidden,
    overflowY: BoxOverflow.hidden,
    whiteSpace: WhiteSpace.nowrap,
    leading: 1,
  );

  @override
  Widget build(BuildContext context) => Watch<String?>(
    on: <Listenable>[session],
    pick: () => item.texture(session.catalogs),
    builder: (BuildContext context, String? picture) => picture == null
        ? StyledBox.text(
            itemInitials(item.material),
            styles: <BoxStyle>[
              _box,
              BoxStyle(
                width: Length.px(size),
                height: Length.px(size),
                fontSize: Length.px(size * .4),
              ),
            ],
          )
        : SpriteView(picture, size: size),
  );
}
