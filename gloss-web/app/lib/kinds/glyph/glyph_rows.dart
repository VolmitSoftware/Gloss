import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/add_button.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../services/image_library.dart';
import '../../stage/sprite_view.dart';
import '../../value/entry_list.dart';
import '../../value/inner_rows.dart';
import '../../value/value_rows.dart';
import '../scoreboard/game_rows.dart' show numbered;

/// How the pictures of a style are called in the history, and how many the
/// server takes.
const int spritesPerStyle = 64;

/// The narrowest and the widest space, which only count together.
final class SpaceRangeRow extends RowSpec {
  const SpaceRangeRow()
    : super(const JsonPath('space.range'), const Words('Range'));

  static const NumberRule _rule = NumberRule(min: -256, max: 256, whole: true);
  static const List<num> _widest = <num>[-256, 256];

  static List<num> _of(Object? stored) => switch (stored) {
    <Object?>[final num least, final num most, ...] => <num>[least, most],
    _ => _widest,
  };

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final List<num> range = _of(context.value(path));
        Widget field(int index, String name) => NumberField(
          id: index == 0 ? edit.id : null,
          label: name,
          value: range[index].toDouble(),
          rule: _rule,
          locked: edit.locked,
          onRefused: edit.refuse,
          width: 96,
          onWrite: (double? next) => next == null
              ? null
              : edit.write(<num>[
                  for (final (int at, num bound) in range.indexed)
                    at == index ? next.round() : bound,
                ]),
        );
        return StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(
              display: BoxDisplay.flex,
              align: BoxAlign.center,
              wrap: true,
              columnGap: Length.px(6),
              rowGap: Length.px(4),
            ),
          ],
          children: <Widget>[
            field(0, huiText('Minimum')),
            field(1, huiText('Maximum')),
          ],
        );
      });
}

/// How much of the picture stands over the line. Without a value it is one
/// pixel less than the height.
final class AscentRow extends RowSpec {
  const AscentRow() : super(const JsonPath('ascent'), const Words('Ascent'));

  static const JsonPath _height = JsonPath('height');

  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    context.value(_height),
  ];

  @override
  Widget build(PropertyContext context) {
    final double height = context.number(_height, 8);
    return NumberRow(
      path,
      label!,
      rule: NumberRule(max: height, whole: true),
      fallback: height - 1,
    ).build(context);
  }
}

/// The pictures of a waypoint style, from near to far.
final class SpritesRow extends RowSpec {
  const SpritesRow() : super(const JsonPath('sprites'), const Words('Sprites'));

  static const JsonPath _id = JsonPath('id'), _image = JsonPath('image');
  static const List<RowSpec> _rows = <RowSpec>[
    TextRow.id(),
    ImageRow(_image, Words('Image')),
  ];

  static Map<String, Object?> first([Object? sprites]) => <String, Object?>{
    'id': numbered('sprite', <String>[
      if (sprites is List<Object?>)
        for (final Object? sprite in sprites)
          if (sprite case {'id': final String id}) id,
    ]),
    'image': '',
  };

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'sprite',
      empty: huiText('No sprites'),
      limit: spritesPerStyle,
      least: 1,
      look: (PropertyContext sprite, int index) {
        final String id = sprite.text(_id), image = sprite.text(_image);
        return EntryLook(
          id.isEmpty
              ? huiText('Entry {number}', <String, Object?>{
                  'number': index + 1,
                })
              : id,
          summary: image,
          leading: GlyphPicture(sprite, image),
        );
      },
      body: (PropertyContext sprite, int _, EntryTools _) =>
          InnerRows(sprite, _rows, owner: this, depth: 1),
      unique: (Object? copy, List<Object?> all) => copy is Map<String, Object?>
          ? <String, Object?>{...copy, 'id': first(all)['id']}
          : copy,
      add: (void Function(Object? value) put) => AddButton(
        huiText('Add sprite'),
        () => put(first(context.value(path))),
      ),
    ),
  );
}

/// A picture of the workspace by its path, for a list.
class GlyphPicture extends StatelessWidget {
  const GlyphPicture(this.part, this.path, {super.key});

  final PropertyContext part;
  final String path;

  @override
  Widget build(BuildContext context) {
    final StoredImage? image = part.workspace.images.byPath(path);
    return image == null
        ? ArcaneIcon.imageOff(size: IconSize.sm)
        : SpriteView(image.dataUri, size: 16);
  }
}
