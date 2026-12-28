import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../l10n/hui_localizations.dart';
import '../../property/property_context.dart';
import '../../property/rows/choice_rows.dart' show Choice;
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/catalog.dart';
import '../../value/name_field.dart';
import '../../value/name_source.dart';
import 'waypoint_styles.dart';

/// The picture of a waypoint on the locator bar: one of the game, one of the
/// glyphs in the workspace, or the key of another resource pack.
final class WaypointStyleRow extends RowSpec {
  const WaypointStyleRow(super.path, super.label);

  /// The ones that every client has.
  static const List<Choice> shipped = <Choice>[
    ('default', Words('Default')),
    ('bowtie', Words('Bowtie')),
  ];

  static bool isShipped(String style) =>
      style.isEmpty ||
      shipped.any(
        (Choice choice) =>
            choice.$1 == style || 'minecraft:${choice.$1}' == style,
      );

  static final RegExp _key = RegExp(r'^[a-z0-9_.-]+:[a-z0-9_./-]+$');

  /// As the server checks it.
  static bool isStyle(String style) =>
      shipped.any((Choice choice) => choice.$1 == style) ||
      _key.hasMatch(style) &&
          !style.contains('..') &&
          !style.contains('//') &&
          !style.contains(':/') &&
          !style.endsWith('/');

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => NameField(
      // Nobody can know the styles of other packs, so what somebody types
      // counts as well, as it does for the name of a host.
      source: NameSource(context.session, context.workspace, Catalog.hostnames),
      also: <FoundName>[
        for (final Choice style in shipped)
          FoundName('${style.$1}', note: style.$2.text),
        for (final NamedWaypointStyle style in WaypointStyles.of(
          context.workspace,
        ).all)
          FoundName(style.key, note: style.title),
      ],
      id: edit.id,
      label: edit.label,
      value: context.text(path),
      placeholder: 'default',
      free: true,
      locked: edit.locked,
      onRefused: edit.refuse,
      onName: (String typed) {
        final String style = typed.trim().toLowerCase();
        if (style.isEmpty) return edit.clear();
        return isStyle(style)
            ? edit.write(style)
            : huiText('Use default, bowtie, or a namespaced style key.');
      },
    ),
  );
}
