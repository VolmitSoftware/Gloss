import '../../logic/gloss_show.dart';
import '../../logic/preview_expr.dart';
import '../../model/gloss_inventory.dart';
import '../../property/specs.dart';
import 'chest_pages.dart';

/// The window of a chest as one viewer sees it: the document with one of its
/// looks, slot by slot.
final class ChestWindow {
  const ChestWindow._({
    required this.title,
    required this.columns,
    required this.rows,
    required this.slots,
    required this.cells,
    required this.entries,
    required this.pageSize,
    required this.page,
  });

  /// [look] is one of the looks of [document], or null for Default. [scope]
  /// answers the variables of the source of the list, whose [page] shows.
  factory ChestWindow(
    GlossInventoryDoc document, {
    Map<String, Object?>? look,
    PartRef? lookPart,
    PExprScope? scope,
    int nowMs = 0,
    int page = 0,
  }) {
    final Map<String, Object?> own = _map(look?['presentation']);
    final List<String> ownMask = _mask(own['mask']);
    final Map<String, Object?> ownKeys = _map(own['keys']);
    final List<String> mask = ownMask.isEmpty ? document.mask : ownMask;
    final Map<String, Object?> keys = ownKeys.isEmpty ? document.keys : ownKeys;
    final PartRef? keysIn = ownKeys.isEmpty ? null : lookPart;
    // The slots of a look take the place of those of the document.
    final Map<String, Object?> slots = look == null
        ? document.slots
        : _map(own['slots']);
    final int columns = document.width, rows = document.rows;
    final List<ChestSlot> filled = <ChestSlot>[
      for (int index = 0; index < columns * rows; index++)
        if (_map(slots['$index']) case final Map<String, Object?> body
            when body.isNotEmpty)
          ChestSlot(
            index,
            body: body,
            part: PartRef('slots', '$index', within: lookPart),
          )
        else if (_cell(mask, index, columns) case final String cell)
          ChestSlot(
            index,
            body: _map(keys[cell]),
            part: keys.containsKey(cell)
                ? PartRef('keys', cell, within: keysIn)
                : null,
          )
        else
          ChestSlot(index),
    ];
    final GlossInventoryList? list = document.list;
    // It fills the cells of the mask of the document, also while a look has a
    // mask of its own.
    final List<int> cells = <int>[
      if (list != null && list.area.length == 1)
        for (int index = 0; index < filled.length; index++)
          if (_cell(document.mask, index, columns) == list.area) index,
    ];
    final List<Object?>? entries = list == null
        ? const <Object?>[]
        : _entries(list.source, scope, nowMs);
    final int size = list?.pageSize ?? (cells.isEmpty ? 1 : cells.length);
    // What only the server knows is shown as one entry.
    final int count = entries?.length ?? 1;
    final int shown = ChestPages.clamp(page, count, size);
    if (list != null) {
      final List<Object?> here = ChestPages.of(
        entries ?? const <Object?>[null],
        shown,
        size,
      );
      for (final (int at, int cell) in cells.take(here.length).indexed) {
        filled[cell] = ChestSlot(
          cell,
          body: list.template,
          part: listPart,
          entry: here[at],
          variables: entries == null
              ? const <String, Object>{}
              : _variables(list.varName, here[at]),
        );
      }
    }
    final String title = switch (own['title']) {
      final String title when title.isNotEmpty => title,
      _ => document.title,
    };
    return ChestWindow._(
      title: title,
      columns: columns,
      rows: rows,
      slots: filled,
      cells: cells,
      entries: count,
      pageSize: size,
      page: shown,
    );
  }

  final String title;
  final int columns, rows;
  final List<ChestSlot> slots;

  /// The slots that the list fills, of which a page has [pageSize] or less.
  final List<int> cells;
  final int entries, pageSize, page;

  int get pages => ChestPages.count(entries, pageSize);

  static String? _cell(List<String> mask, int index, int columns) {
    final int row = index ~/ columns, column = index % columns;
    return row < mask.length && column < mask[row].length
        ? mask[row][column]
        : null;
  }

  static List<Object?>? _entries(String source, PExprScope? scope, int nowMs) {
    try {
      final Object value = evalPreviewExpr(
        parsePreviewExpr(source),
        GlossShowScope(scope: scope, nowMs: nowMs),
      );
      return value is List<Object?> ? value : const <Object?>[];
    } on PExprException {
      return null;
    }
  }

  /// What the first entry of [list] brings along.
  static Map<String, Object> firstOf(
    GlossInventoryList list,
    PExprScope? scope,
  ) {
    final List<Object?>? entries = _entries(list.source, scope, 0);
    return entries == null || entries.isEmpty
        ? const <String, Object>{}
        : _variables(list.varName, entries.first);
  }

  static Map<String, Object> _variables(String name, Object? entry) =>
      entry is Map<Object?, Object?>
      ? <String, Object>{
          for (final MapEntry<Object?, Object?> value in entry.entries)
            '$name.${value.key}': ?value.value,
        }
      : <String, Object>{name: ?entry};
}

/// The list, which is one part.
const PartRef listPart = PartRef('list', 'list');

final class ChestSlot {
  const ChestSlot(
    this.index, {
    this.body = const <String, Object?>{},
    this.part,
    this.entry,
    this.variables = const <String, Object>{},
  });

  final int index;

  /// Empty where the game draws nothing.
  final Map<String, Object?> body;

  /// The key, the slot or the list that fills it.
  final PartRef? part;

  /// The entry of the list that fills it, and what that brings along.
  final Object? entry;
  final Map<String, Object> variables;

  bool get listed => part == listPart;
}

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const <String, Object?>{};

List<String> _mask(Object? value) => value is List<Object?>
    ? <String>[
        for (final Object? row in value)
          if (row is String) row,
      ]
    : const <String>[];

/// The slots of the look or the document that have no item yet, for a new one.
List<int> freeSlots(ChestWindow window) => <int>[
  for (final ChestSlot slot in window.slots)
    if (slot.part == null) slot.index,
];
