import 'dart:math' as math;

import '../../property/json_path.dart';
import 'mask_row.dart';

/// The rows that the list of [document] needs, which has no other place.
int fewestRows(Map<String, Object?> document) {
  final Object? area = const JsonPath('list.area').read(document);
  if (area is! String || area.isEmpty) return 1;
  final int row = maskOf(document['mask'])
      .indexWhere((String row) => row.contains(area));
  return math.max(1, row + 1);
}

/// [document] with [rows] rows of nine. The server refuses a file with items
/// below the last row, so they go.
Map<String, Object?> chestWithRows(Map<String, Object?> document, int rows) {
  Map<String, Object?> fitted(Map<String, Object?> window) => <String, Object?>{
    for (final MapEntry<String, Object?> entry in window.entries)
      entry.key: switch ((entry.key, entry.value)) {
        ('mask', final List<Object?> mask) => mask.take(rows).toList(),
        ('slots', final Map<String, Object?> slots) => <String, Object?>{
          for (final MapEntry<String, Object?> slot in slots.entries)
            if ((int.tryParse(slot.key.trim()) ?? 0) < rows * 9)
              slot.key: slot.value,
        },
        _ => entry.value,
      },
  };
  return <String, Object?>{
    for (final MapEntry<String, Object?> entry in fitted(document).entries)
      entry.key: switch ((entry.key, entry.value)) {
        ('resolution', _) => '9x$rows',
        ('variants', final List<Object?> looks) => <Object?>[
          for (final Object? look in looks)
            if (look case <String, Object?>{
              'presentation': final Map<String, Object?> window,
            })
              <String, Object?>{...look, 'presentation': fitted(window)}
            else
              look,
        ],
        _ => entry.value,
      },
    if (!document.containsKey('resolution')) 'resolution': '9x$rows',
  };
}

/// [document] with what fills the slots [from] and [to] of a window with
/// [columns] exchanged. [holder] is the window of the open look, or the
/// document itself.
Map<String, Object?> chestExchanged(
  Map<String, Object?> document,
  int from,
  int to, {
  required int columns,
  JsonPath holder = JsonPath.document,
}) {
  final JsonPath slotsAt = holder.join(const JsonPath('slots'));
  final JsonPath maskAt = holder.join(const JsonPath('mask'));
  final Map<String, Object?> slots = switch (slotsAt.read(document)) {
    final Map<String, Object?> slots => slots,
    _ => const <String, Object?>{},
  };
  final Object? one = slots['$from'], other = slots['$to'];
  Object? next = document;
  if (one != null || other != null) {
    next = jsonWith(next, slotsAt, <String, Object?>{
      for (final MapEntry<String, Object?> slot in slots.entries)
        if (slot.key != '$from' && slot.key != '$to') slot.key: slot.value,
      '$to': ?one,
      '$from': ?other,
    });
  }
  if (one != null && other != null) return next! as Map<String, Object?>;
  // A look without a mask has the one of the document.
  final List<String> own = maskOf(maskAt.read(document));
  final List<String> mask = own.isEmpty ? maskOf(document['mask']) : own;
  String letter(int slot) {
    final int row = slot ~/ columns, column = slot % columns;
    return row < mask.length && column < mask[row].length
        ? mask[row][column]
        : ' ';
  }

  final String fromLetter = letter(from), toLetter = letter(to);
  if (fromLetter == toLetter) return next! as Map<String, Object?>;
  final int rows = math.max(mask.length, math.max(from, to) ~/ columns + 1);
  return jsonWith(next, maskAt, <Object?>[
        for (int row = 0; row < rows; row++)
          <String>[
            for (int column = 0; column < columns; column++)
              switch (row * columns + column) {
                final int slot when slot == from => toLetter,
                final int slot when slot == to => fromLetter,
                final int slot => letter(slot),
              },
          ].join(),
      ])!
      as Map<String, Object?>;
}
