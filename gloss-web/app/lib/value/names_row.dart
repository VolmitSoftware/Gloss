import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/code_letters.dart';
import '../l10n/hui_localizations.dart';
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../stage/sprite_view.dart';
import 'catalog.dart';
import 'name_field.dart';
import 'name_source.dart';

/// Several names out of a [catalog]. Other names count as well, such as those
/// of a newer server and patterns with `*`.
final class NamesRow extends RowSpec {
  const NamesRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    required this.catalog,
    this.limit,
  });

  final Catalog catalog;

  /// How many names the server takes.
  final int? limit;

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final List<Object?> names = switch (context.value(path)) {
          final List<Object?> list => list,
          _ => const <Object?>[],
        };
        String? write(List<Object?> next) =>
            next.isEmpty && context.defaultAt(path) == null
            ? edit.clear()
            : edit.write(next);
        final NameSource source = NameSource(
          context.session,
          context.workspace,
          catalog,
          // A list of blocks or of entities is a list of Bukkit names.
          form: switch (catalog) {
            Catalog.blocks || Catalog.entities => NameForm.upper,
            _ => null,
          },
        );
        return _Names(
          names: names,
          source: source,
          id: edit.id,
          label: edit.label,
          locked: edit.locked,
          onRefused: edit.refuse,
          onRemove: (int at) =>
              edit.refuse(write(List<Object?>.of(names)..removeAt(at))),
          onAdd: (String typed) {
            final List<Object?> next = List<Object?>.of(names);
            for (final String name in typed.split(',')) {
              if (next.contains(name)) {
                return huiText('{key} is already here.', <String, Object?>{
                  'key': name,
                });
              }
              next.add(name);
            }
            if (limit case final int most when next.length > most) {
              return huiText('At most {max}', <String, Object?>{'max': most});
            }
            return write(next);
          },
        );
      });
}

class _Names extends StatelessWidget {
  const _Names({
    required this.names,
    required this.source,
    required this.id,
    required this.label,
    required this.locked,
    required this.onRefused,
    required this.onRemove,
    required this.onAdd,
  });

  final List<Object?> names;
  final NameSource source;
  final String id, label;
  final bool locked;
  final ValueChanged<String?> onRefused;
  final ValueChanged<int> onRemove;
  final String? Function(String name) onAdd;

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    rowGap: Length.px(4),
    minWidth: Length.zero,
  );
  static const BoxStyle _chips = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(4),
    rowGap: Length.px(4),
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_column],
    children: <Widget>[
      if (names.isNotEmpty)
        StyledBox(
          styles: const <BoxStyle>[_chips],
          semantics: BoxSemantics(role: BoxRole.list, label: label),
          children: <Widget>[
            for (final (int index, Object? name) in names.indexed)
              NameChip(
                '$name',
                picture: source.hasPictures ? source.pictureOf('$name') : null,
                onRemove: locked ? null : () => onRemove(index),
                key: ValueKey<String>('$index $name'),
              ),
          ],
        ),
      if (!locked)
        NameField(
          source: source,
          id: id,
          label: label,
          value: '',
          placeholder: huiText('Add'),
          free: true,
          adds: true,
          onRefused: onRefused,
          onName: onAdd,
        )
      else if (names.isEmpty)
        StyledBox.text(
          huiText('None'),
          styles: <BoxStyle>[BoxStyle(color: WorkColors.of(context).muted)],
        ),
    ],
  );
}

/// One name of several, with a way to take it out.
class NameChip extends StatelessWidget {
  const NameChip(this.name, {this.picture, this.onRemove, super.key});

  final String name;
  final String? picture;
  final VoidCallback? onRemove;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.inlineFlex,
    align: BoxAlign.center,
    columnGap: Length.px(4),
    minWidth: Length.zero,
    maxWidth: Length.full,
    minHeight: Length.px(26),
    padding: Insets.only(start: Length.px(7), end: Length.px(1)),
    corners: BoxCorners.all(Length.px(4)),
  );
  static const BoxStyle _alone = BoxStyle(
    padding: Insets.symmetric(horizontal: Length.px(7)),
  );
  static const BoxStyle _name = BoxStyle(
    display: BoxDisplay.block,
    minWidth: Length.zero,
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors colors = WorkColors.of(context);
    return StyledBox(
      semantics: const BoxSemantics(role: BoxRole.listItem),
      styles: <BoxStyle>[
        _box,
        if (onRemove == null) _alone,
        BoxStyle(
          background: colors.toggle,
          border: BoxLines.all(BoxLine(1, colors.border)),
        ),
      ],
      children: <Widget>[
        if (picture case final String picture) SpriteView(picture, size: 16),
        StyledBox.text(name, styles: <BoxStyle>[_name, codeLetters(context)]),
        if (onRemove case final VoidCallback remove)
          IconButton(
            icon: ArcaneIcon.x(size: IconSize.xs),
            size: ButtonSize.iconSm,
            tooltip: huiText('Remove {name}', <String, Object?>{'name': name}),
            onPressed: remove,
          ),
      ],
    );
  }
}
