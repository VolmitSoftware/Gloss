import 'package:arcane_ui/arcane_ui.dart';

import '../../config/defaults.dart';
import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';

/// The id of a component. Everything that knows the component by it goes on
/// with the new one: the selection, the open part, the face of a toggle.
final class ComponentIdRow extends RowSpec {
  const ComponentIdRow()
    : super(const JsonPath('id'), const Words('Id'), needed: true);

  @override
  String nameField(PropertyContext part) => rowId(part, path);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => EditField(
      id: edit.id,
      label: edit.label,
      value: context.text(path),
      code: true,
      whenLeft: true,
      locked: edit.locked,
      back: context.session.ui.wayBack,
      onRefused: edit.refuse,
      onText: (String text) => _write(context, edit, text),
    ),
  );

  static String? _write(PropertyContext part, RowEdit edit, String text) {
    if (text.trim().isEmpty) return huiText('A name cannot be empty.');
    final EditorStore store = part.workspace.store;
    final String from = part.text(const JsonPath('id'));
    final String id = sanitizeComponentId(text);
    if (id == from) return null;
    if (store.lookComponents.any((HuiComponent each) => each.id == id)) {
      return huiText('Another component already uses this id.');
    }
    // One that shares its id with another is known by its place.
    if (part.part.key != from) {
      final String? refused = edit.write(id);
      if (refused == null) store.select(id);
      return refused;
    }
    store.renameComponent(from, id);
    return null;
  }
}

/// A switch that says more about itself while another setting stands against
/// it.
final class NotedSwitchRow extends RowSpec {
  const NotedSwitchRow(super.path, super.label, this.note);

  final String? Function(PropertyContext context) note;

  @override
  Object? watch(PropertyContext context) =>
      (context.value(path), note(context));

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: context.flag(path),
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked ? null : (bool on) => edit.refuse(edit.write(on)),
    ),
    note: note(context),
  );
}

/// The placeholder that a toggle reads. One of the list takes the place of the
/// whole text, because the server compares all of it.
final class PlaceholderRow extends RowSpec {
  const PlaceholderRow(super.path, super.label);

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.start,
    columnGap: Length.px(4),
    minWidth: Length.zero,
  );
  static const BoxStyle _grows = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
  );

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final Widget field = EditField(
      id: edit.id,
      label: edit.label,
      value: context.text(path),
      placeholder: '%essentials_fly%',
      code: true,
      locked: edit.locked,
      onRefused: edit.refuse,
      onText: edit.write,
    );
    if (edit.locked) return field;
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        StyledBox(styles: const <BoxStyle>[_grows], children: <Widget>[field]),
        ArcaneDropdownMenu(
          menuLabel: huiText('Placeholders'),
          trigger: IconButton(
            icon: ArcaneIcon.percent(size: IconSize.sm),
            size: ButtonSize.iconSm,
            tooltip: huiText('Placeholders'),
            semanticLabel: huiText('Placeholders'),
          ),
          items: <ArcaneMenuItem>[
            for (final (String token, Words about)
                in context.session.catalogs.placeholders)
              MenuItemAction(
                label: token,
                description: about.text,
                onSelect: () => edit.refuse(edit.write(token)),
              ),
          ],
        ),
      ],
    );
  });
}

// --- the hitbox ----------------------------------------------------------------------------

const JsonPath _hitbox = JsonPath('data.hitbox');

/// Writes some values of the hitbox; null takes one out. A hitbox that says
/// nothing leaves the file.
String? writeHitbox(PropertyContext part, Map<String, Object?> values) {
  final Map<String, Object?> hitbox = <String, Object?>{
    ...?switch (part.value(_hitbox)) {
      final Map<String, Object?> written => written,
      _ => null,
    },
    ...values,
  }..removeWhere((String key, Object? value) => value == null);
  final JsonPath place = part.root.join(_hitbox);
  final String step = 'change ${huiText('Hitbox')}';
  return hitbox.isEmpty
      ? part.document.clear(place, step: step)
      : part.document.write(place, hitbox, step: step);
}

/// Whether the hitbox goes where the component goes. Turned off it stands
/// where it is, measured from the middle of the menu.
final class HitboxLinkRow extends RowSpec {
  const HitboxLinkRow()
    : super(
        const JsonPath('data.hitbox.anchor'),
        const Words('Moves with the component'),
      );

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: context.text(path) != HuiHitboxAnchor.menu.name,
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked
          ? null
          : (bool on) => context.workspace.store.setHitboxAnchor(
              context.text(const JsonPath('id')),
              on ? HuiHitboxAnchor.button : HuiHitboxAnchor.menu,
            ),
    ),
  );
}

/// Whether the hitbox has a size of its own.
bool hasHitboxSize(PropertyContext part) =>
    part.value(const JsonPath('data.hitbox.width')) != null &&
    part.value(const JsonPath('data.hitbox.height')) != null;

final class HitboxSizeRow extends RowSpec {
  const HitboxSizeRow() : super(_hitbox, const Words('Custom size'));

  /// The size alone. The offset and the anchor have rows of their own.
  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: hasHitboxSize(context),
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked
          ? null
          : (bool on) => edit.refuse(
              writeHitbox(context, <String, Object?>{
                'width': on ? huiDefaultHitboxWidth : null,
                'height': on ? huiDefaultHitboxHeight : null,
              }),
            ),
    ),
  );
}
