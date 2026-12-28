import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../services/image_library.dart';
import '../stage/sprite_view.dart';
import 'catalog.dart';
import 'entry_list.dart';
import 'image_upload.dart';
import 'inner_rows.dart';
import 'name_field.dart';
import 'name_source.dart';

/// A picture of the workspace by its path, or [several] of them. A picture
/// that has to have a [size] keeps its pixels when it is uploaded.
final class ImageRow extends RowSpec {
  const ImageRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.several = false,
    this.size,
    this.empty,
  });

  final bool several;
  final ({int width, int height})? size;

  /// What an empty list says.
  final Words? empty;

  @override
  Widget build(PropertyContext context) => several
      ? WholeRow(
          context,
          this,
          EntryList(
            part: context,
            path: path,
            label: labelOf(context, this),
            entry: 'image',
            empty: (empty ?? const Words('No images')).text,
            look: _look,
            add: (_) => ImageButtons(
              session: context.session,
              workspace: context.workspace,
              several: true,
              serverIcon: size != null,
              named: true,
              onImages: (List<StoredImage> images) => _add(context, images),
            ),
          ),
        )
      : PropertyRow(context, this, (RowEdit edit) => _field(context, edit));

  static EntryLook _look(PropertyContext entry, int index) {
    final Object? value = entry.value(JsonPath.document);
    final String name = value is String ? value : '';
    final StoredImage? image = entry.workspace.images.byPath(name);
    return EntryLook(
      name.isEmpty
          ? huiText('Image {number}', <String, Object?>{'number': index + 1})
          : name,
      leading: image == null
          ? ArcaneIcon.imageOff(size: IconSize.sm)
          : SpriteView(image.dataUri, size: 20),
      muted: name.isEmpty,
      menu: <ArcaneMenuItem>[
        MenuItemAction(
          label: huiText('Choose an image'),
          icon: ArcaneIcon.images(size: IconSize.sm),
          onSelect: () => entry.session.dialogs.images(
            onUse: (List<StoredImage> images) {
              if (images.isEmpty) return;
              final String? problem = entry.document.write(
                entry.root,
                images.first.path,
                step: 'change image',
              );
              if (problem != null) entry.session.messages.problem(problem);
            },
          ),
        ),
      ],
    );
  }

  /// All of them are one step.
  void _add(PropertyContext context, List<StoredImage> images) {
    final Object? list = context.value(path);
    final String? problem = context.document.write(
      context.root.join(path),
      <Object?>[
        if (list is List<Object?>) ...list,
        for (final StoredImage image in images) image.path,
      ],
      step: 'add image',
    );
    if (problem != null) context.session.messages.problem(problem);
  }

  Widget _field(PropertyContext context, RowEdit edit) => StyledBox(
    styles: const <BoxStyle>[
      BoxStyle(
        display: BoxDisplay.flex,
        align: BoxAlign.center,
        columnGap: Length.px(4),
        minWidth: Length.zero,
      ),
    ],
    children: <Widget>[
      StyledBox(
        styles: const <BoxStyle>[
          BoxStyle(
            display: BoxDisplay.flex,
            direction: FlexDirection.column,
            grow: 1,
            basis: Length.zero,
            minWidth: Length.zero,
          ),
        ],
        children: <Widget>[
          NameField(
            source: NameSource(
              context.session,
              context.workspace,
              Catalog.images,
            ),
            id: edit.id,
            label: edit.label,
            value: context.text(path),
            placeholder: huiText('logo.png'),
            free: true,
            locked: edit.locked,
            onRefused: edit.refuse,
            onName: (String name) =>
                name.isEmpty ? edit.clear() : edit.write(name),
          ),
        ],
      ),
      if (!edit.locked)
        ImageButtons(
          session: context.session,
          workspace: context.workspace,
          serverIcon: size != null,
          onImages: (List<StoredImage> images) =>
              edit.refuse(edit.write(images.first.path)),
        ),
    ],
  );
}
