import 'package:arcane_ui/arcane_ui.dart';

import 'slots.dart';

/// A small picture with hard pixel edges: an item, a face, a favicon.
class SpriteView extends StatelessWidget {
  const SpriteView(
    this.path, {
    this.label = '',
    this.part,
    this.size = 16,
    super.key,
  });

  /// A shipped file or a data address.
  final String path;

  /// Empty for a picture beside its name.
  final String label;

  /// In pixels of the file; the whole of it when null.
  final ({double x, double y, double width, double height})? part;

  /// The side of the square it takes.
  final double size;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      BoxStyle(
        width: Length.px(size),
        height: Length.px(size),
        shrink: 0,
        display: BoxDisplay.inlineBlock,
      ),
    ],
    children: <Widget>[
      PlatformSlot<Sprite>(
        spriteSlot,
        Sprite(path, label: label, part: part, size: size),
        fallback: const SizedBox.shrink(),
      ),
    ],
  );
}
