/// The stack label text, ported from Gloss `DropNameFormatter.java` and the
/// `RealDropSettingsDoc.Labels` normalization the server applies at load.
library;

import '../model/gloss_real_drops.dart';
import '../model/gloss_names.dart';

String glossDropMaterialName(
  String materialKey, {
  GlossNamesCatalog names = const GlossNamesCatalog(),
}) => names.name(GlossNameCategory.materials, materialKey);

/// `RealDropSettingsDoc.cleanNames`: keys trimmed and upper-cased, entries
/// with a blank key or a blank name dropped, file order kept.
Map<String, String> glossDropLabelNames(Map<String, String> names) =>
    <String, String>{
      for (final MapEntry<String, String> entry in names.entries)
        if (entry.key.trim().isNotEmpty && entry.value.trim().isNotEmpty)
          entry.key.trim().toUpperCase(): entry.value,
    };

/// The `{type}` a stack of [material] renders with: the item's own
/// [displayName] when [GlossRealDropLabels.useItemDisplayNames] is on and it
/// has one, otherwise the authored per-material name, otherwise the Title Case
/// material name.
String glossDropTypeName(
  GlossRealDropLabels labels,
  String material, {
  String? displayName,
  GlossNamesCatalog names = const GlossNamesCatalog(),
}) {
  if (labels.useItemDisplayNames &&
      displayName != null &&
      displayName.trim().isNotEmpty) {
    return displayName;
  }
  final String key = material.toUpperCase();
  return glossDropLabelNames(labels.names)[key] ??
      glossDropMaterialName(key, names: names);
}

/// A stack inside a bundle: its material and how many.
typedef DropContent = (String material, int amount);

/// The raw label the server renders for a stack: [GlossRealDropLabels.format],
/// or the shipped default when it is blank, with every `{count}` replaced by
/// [count] — one included — and every `{type}` by [glossDropTypeName]. A
/// bundle with [contents] has formats of its own.
String glossDropLabel(
  GlossRealDropLabels labels, {
  required String material,
  required int count,
  String? displayName,
  List<DropContent> contents = const <DropContent>[],
  GlossNamesCatalog names = const GlossNamesCatalog(),
}) {
  if (material.toUpperCase() == 'BUNDLE' && contents.isNotEmpty) {
    return _bundleLabel(labels, contents, names);
  }
  final String format = labels.format.trim().isEmpty
      ? glossRealDropLabelFormatDefault
      : labels.format;
  return format
      .replaceAll('{count}', '$count')
      .replaceAll(
        '{type}',
        glossDropTypeName(
          labels,
          material,
          displayName: displayName,
          names: names,
        ),
      );
}

/// `DropNameFormatter.formatBundle` and `formatBundleLines`.
String _bundleLabel(
  GlossRealDropLabels labels,
  List<DropContent> contents,
  GlossNamesCatalog names,
) {
  final Map<String, int> amounts = <String, int>{};
  int total = 0;
  for (final (String material, int amount) in contents) {
    final String name = glossDropTypeName(labels, material, names: names);
    amounts[name] = (amounts[name] ?? 0) + amount;
    total += amount;
  }
  final List<MapEntry<String, int>> all = amounts.entries.toList()
    ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
      final int larger = b.value.compareTo(a.value);
      return larger != 0 ? larger : a.key.compareTo(b.key);
    });
  final GlossRealDropLabelBundle bundle = labels.bundle;
  String format(String written, String shipped) =>
      written.trim().isEmpty ? shipped : written;
  final Iterable<MapEntry<String, int>> shown = all.take(
    bundle.entryLimit.clamp(1, 10),
  );
  final int left = all.length - shown.length;
  if (!bundle.vertical) {
    return format(bundle.format, glossRealDropBundleFormatDefault)
        .replaceAll('{total}', '$total')
        .replaceAll(
          '{contents}',
          <String>[
            for (final MapEntry<String, int> it in shown)
              '${it.value}x ${it.key}',
            if (left > 0) '+$left more',
          ].join('&8, &7'),
        );
  }
  return <String>[
    format(
      bundle.headerFormat,
      glossRealDropBundleHeaderFormatDefault,
    ).replaceAll('{total}', '$total'),
    for (final MapEntry<String, int> it in shown)
      format(
        bundle.entryFormat,
        glossRealDropBundleEntryFormatDefault,
      ).replaceAll('{count}', '${it.value}').replaceAll('{type}', it.key),
    if (left > 0)
      format(
        bundle.moreFormat,
        glossRealDropBundleMoreFormatDefault,
      ).replaceAll('{remaining}', '$left'),
  ].join('\n');
}
